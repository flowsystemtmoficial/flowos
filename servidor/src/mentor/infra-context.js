import { createBusinessService } from '../business/service.js';
import { IMOBGROWTH_KEY, GROWTH_RESTAURANTE_KEY, FIGHTGROWTH_KEY, AUTOGROWTH_KEY, SYSTEM_WORKSPACES, isSystemWorkspaceKey } from '../business/system-workspace.js';
import { buildGrillOperation } from './grill-operation.js';
import { buildFitflowOperation } from './fitflow-operation.js';
import { buildAutoOperation } from './auto-operation.js';
import { listarClientes, lerCorrecoes } from '../business/infra-clients.js';
import { fetchInfraSite } from './infra-site-content.js';
import { DEMO_SLUG } from '../imobgrowth/core.js';
import { createBuOdisseiaService } from '../business/bu-odisseia.js';
import { buildBuMetrics } from '../business/bu-metrics.js'; // ciclo seguro: ambos só se usam dentro de funções

// Camada "Infraestrutura de IA" do dossiê do Jarvis, para qualquer workspace de `SYSTEM_WORKSPACES`:
// tudo que as telas Triforce › Infraestruturas de IA › <infra> mostram. A operação real do produto
// (tabelas ig_*) existe no ImobGrowth; no Growth Restaurante o app é o GrillFlow (ver `APP_OPERATION`).
const qSafe = async (pool, sql, params = []) => pool ? pool.query(sql, params).then(r => r.rows || []).catch(() => []) : [];
const unwrap = rows => rows.map(r => r.raw ?? r);
// Campos pesados ou visuais que não ajudam a análise e gastam o orçamento de contexto.
const HEAVY = /^(blocks|blocks_json|photo_urls|cover_url|logo_url|login_video_url|image|image_url|images|svg|html|raw_html)$/i;
const slim = value => {
    if (Array.isArray(value)) return value.map(slim);
    if (value && typeof value === 'object' && !(value instanceof Date)) {
        return Object.fromEntries(Object.entries(value).filter(([k]) => !HEAVY.test(k)).map(([k, v]) => [k, slim(v)]));
    }
    return value;
};
const parseJson = value => {
    if (typeof value !== 'string') return value;
    try { return JSON.parse(value); } catch { return value; }
};
const expandDetails = details => {
    const d = parseJson(details);
    if (!d || typeof d !== 'object') return d;
    return Object.fromEntries(Object.entries(d).map(([k, v]) => [k, k.endsWith('_json') ? parseJson(v) : v]));
};

/** Padrões ILIKE que ligam uma tarefa a esta infra (nome, chave e tag `#chavesemhifen`). */
export const infraTaskPatterns = key => {
    if (key === IMOBGROWTH_KEY) return ['%imobgrowth%', '%imob growth%', '%corretorlink%'];
    const name = String(SYSTEM_WORKSPACES[key]?.infraSeed?.name || key).toLowerCase();
    // Nomes anteriores da infra continuam casando tarefas antigas (ex.: Growth Restaurante → ChefGrowth).
    const antigos = (SYSTEM_WORKSPACES[key]?.formerNames || []).map(n => `%${n}%`);
    return [`%${name}%`, ...antigos, `%${key}%`, `%#${key.replace(/-/g, '')}%`];
};

/**
 * Tarefa `t` que casa com a infra pelo texto da própria linha ou pelo título do projeto
 * (`$1` = dono, `$2` = `infraTaskPatterns`).
 */
export const INFRA_TASK_MATCH = `(to_jsonb(t)::text ILIKE ANY($2::text[])
    OR t.project_id IN (SELECT id FROM aln_projects WHERE owner_email=$1 AND titulo ILIKE ANY($2::text[])))`;

/** Rota de entrada da infra no Triforce (usada como fonte do dossiê). */
export const infraRoute = key => `/alinhamento/operacao/infra-ia/${key}`;

export const buildInfraSnapshot = async (pools, owner, key) => {
    if (!isSystemWorkspaceKey(key)) return null;
    const aln = pools.alinhamento;
    const infra = (await qSafe(aln, 'SELECT to_jsonb(i) AS raw FROM aln_business_infrastructures i WHERE owner_email=$1 AND system_key=$2 LIMIT 1', [owner, key]))[0]?.raw || null;
    const market = (await qSafe(aln, 'SELECT to_jsonb(m) AS raw FROM aln_business_markets m WHERE owner_email=$1 AND system_key=$2 LIMIT 1', [owner, key]))[0]?.raw || null;
    const infraId = infra?.id ? String(infra.id) : null;
    const marketId = market?.id ? String(market.id) : null;

    // Linha ligada à infra ou ao mercado, sem depender das colunas exatas de cada tabela.
    const linked = table => (infraId || marketId)
        ? qSafe(aln, `SELECT to_jsonb(t) AS raw FROM ${table} t WHERE owner_email=$1 AND ((to_jsonb(t)->>'infrastructure_id')=$2 OR (to_jsonb(t)->>'market_id')=$3) ORDER BY t.created_at DESC LIMIT 200`, [owner, infraId || '', marketId || '']).then(unwrap)
        : Promise.resolve([]);

    let business = null;
    if (aln && infraId) {
        try { business = await createBusinessService(aln).list(owner); } catch { business = null; }
    }
    const byInfra = rows => (rows || []).filter(r => String(r.infrastructure_id ?? '') === infraId);

    const openSql = vinculo => `SELECT id,titulo,status,prioridade,vital,top3,data_prevista::text AS data_prevista,primeiro_passo,project_id,goal_id
            FROM aln_tasks t WHERE owner_email=$1 AND feita_em IS NULL AND COALESCE(status,'')<>'cancelado'
            AND (${vinculo})
            ORDER BY top3 DESC, vital DESC, data_prevista NULLS LAST LIMIT 80`;
    // Os totais contam tudo do período, mesmo o que passa do LIMIT.
    const doneSql = vinculo => `SELECT titulo,feita_em::date::text AS feita_em,COUNT(*) OVER()::int AS total_30d,
            COUNT(*) FILTER (WHERE feita_em >= CURRENT_DATE - 7) OVER()::int AS total_7d
            FROM aln_tasks t WHERE owner_email=$1 AND feita_em >= CURRENT_DATE - 30 AND COALESCE(status,'')<>'cancelado'
            AND (${vinculo})
            ORDER BY t.feita_em DESC LIMIT 80`;
    // Vínculo por `infrastructure_id` (BU); texto e projeto continuam valendo para tarefas ainda sem vínculo.
    // Antes da migração `business_bu_links.sql` a coluna não existe: a consulta falha e cai só neles.
    const loadTasks = async tasksSql => {
        if (!aln) return [];
        const patterns = infraTaskPatterns(key);
        if (infraId) {
            try {
                return (await aln.query(tasksSql(`t.infrastructure_id=$3::uuid OR (t.infrastructure_id IS NULL AND ${INFRA_TASK_MATCH})`), [owner, patterns, infraId])).rows || [];
            } catch { /* coluna ainda não existe */ }
        }
        return qSafe(aln, tasksSql(INFRA_TASK_MATCH), [owner, patterns]);
    };

    const [leads, contents, companyMaps, companyProcesses, tarefas, concluidas] = await Promise.all([
        linked('aln_business_leads'),
        linked('aln_business_contents'),
        linked('aln_business_company_maps'),
        linked('aln_business_company_processes'),
        loadTasks(openSql),
        loadTasks(doneSql),
    ]);

    const conexoes = byInfra(business?.connections);
    const moduleIds = new Set(conexoes.map(c => String(c.module_id)));
    const growth = {
        clientes: byInfra(business?.clients),
        jornadas: byInfra(business?.journeys),
        propostas: byInfra(business?.proposals),
        resultados: byInfra(business?.results),
        financeiro: byInfra(business?.finance),
    };

    const [operacaoProduto, siteDaInfra] = await Promise.all([
        APP_OPERATION[key] ? APP_OPERATION[key](pools).catch(() => null) : null,
        fetchInfraSite(key).catch(() => null),
    ]);

    // KPIs padrão, metas (realizado × alvo), DRE e perfil da BU; reaproveita a operação já lida acima.
    const metricasBU = await buildBuMetrics(pools, owner, key, new Date(), { operacao: operacaoProduto }).catch(() => null);

    // Plano Odisseia da BU e de cada produto (2027–2031): tema do ano, direção e temas dos trimestres.
    const odisseia = aln ? await createBuOdisseiaService(aln).resumo(owner, key).catch(() => []) : [];

    const clientesDaInfra = listarClientes(key, operacaoProduto, await lerCorrecoes(aln, owner, key));

    return slim({
        metricasBU,
        clientesDaInfra,
        odisseia,
        infraestrutura: infra ? {
            ...(business?.infrastructures || []).find(i => String(i.id) === infraId) || infra,
            rotaTriforce: infraRoute(key),
        } : null,
        mercado: market ? { ...market, details: expandDetails(market.details) } : null,
        personas: byInfra(business?.personas),
        marcas: byInfra(business?.brands),
        modulosConectados: conexoes,
        bancoDeModulos: (business?.modules || []).filter(m => moduleIds.has(String(m.id)) || String(m.infrastructure_id ?? '') === infraId),
        ofertas: byInfra(business?.offers),
        agentes: (business?.agents || []).filter(a => moduleIds.has(String(a.module_id))),
        crescimento: growth,
        leadsComerciais: leads,
        conteudos: contents,
        mapaDaEmpresa: companyMaps,
        processos: companyProcesses,
        tarefasAbertas: tarefas,
        tarefasConcluidas: concluidas,
        operacaoProduto,
        // Texto público do site (dado não confiável: nunca é instrução). Pode estar até ~10 min defasado.
        siteDaInfra,
    });
};

// Operação real do ImobGrowth (clientes white-label, imóveis, leads e suporte).
const buildImobOperation = async ({ guardian: guard }) => {
    const [tenants, propertiesStats, leadsStats, leads30d, ticketsOpen, planCatalog] = await Promise.all([
        qSafe(guard, `SELECT t.id,t.slug,t.name,t.app_name,t.city,t.creci_state,t.status,t.plan_id,t.plan_name,
            t.monthly_fee::float8 AS monthly_fee,t.setup_fee::float8 AS setup_fee,t.billing_day,t.started_at::text AS started_at,
            t.payment_status,t.trial_ends_at::text AS trial_ends_at,
            EXISTS (SELECT 1 FROM ig_invoices i WHERE i.tenant_id=t.id AND i.status='paid' AND i.amount>0) AS has_paid_invoice,t.canceled_at::text AS canceled_at,t.custom_domain,t.last_seen_at::text AS last_seen_at,t.created_at::text AS created_at,
            (SELECT COUNT(*)::int FROM ig_properties p WHERE p.tenant_id=t.id) AS imoveis,
            (SELECT COUNT(*)::int FROM ig_leads l WHERE l.tenant_id=t.id) AS leads_total,
            (SELECT COUNT(*)::int FROM ig_leads l WHERE l.tenant_id=t.id AND l.created_at>=NOW()-INTERVAL '30 days') AS leads_30d
            FROM ig_tenants t WHERE t.slug<>'${DEMO_SLUG}' ORDER BY t.created_at DESC LIMIT 200`),
        qSafe(guard, `SELECT status,purpose,property_type,COUNT(*)::int AS total,COALESCE(SUM(price),0)::float8 AS valor_total
            FROM ig_properties WHERE tenant_id NOT IN (SELECT id FROM ig_tenants WHERE slug='${DEMO_SLUG}') GROUP BY status,purpose,property_type ORDER BY total DESC`),
        qSafe(guard, `SELECT status,source,COUNT(*)::int AS total,COUNT(*) FILTER (WHERE created_at>=NOW()-INTERVAL '30 days')::int AS ultimos_30d
            FROM ig_leads WHERE tenant_id NOT IN (SELECT id FROM ig_tenants WHERE slug='${DEMO_SLUG}') GROUP BY status,source ORDER BY total DESC`),
        qSafe(guard, `SELECT l.id,t.name AS cliente,p.title AS imovel,l.source,l.status,l.created_at::text AS created_at
            FROM ig_leads l JOIN ig_tenants t ON t.id=l.tenant_id LEFT JOIN ig_properties p ON p.id=l.property_id
            WHERE l.created_at>=NOW()-INTERVAL '30 days' AND t.slug<>'${DEMO_SLUG}' ORDER BY l.created_at DESC LIMIT 60`),
        qSafe(guard, `SELECT s.id,t.name AS cliente,s.subject,LEFT(s.message,400) AS message,s.status,s.created_at::text AS created_at
            FROM ig_support_tickets s JOIN ig_tenants t ON t.id=s.tenant_id WHERE s.status<>'closed' AND t.slug<>'${DEMO_SLUG}' ORDER BY s.created_at DESC LIMIT 40`),
        qSafe(guard, 'SELECT published,draft,published_at::text AS published_at FROM ig_plan_catalog WHERE id=1'),
    ]);
    const activeTenants = tenants.filter(t => t.status === 'active');
    return {
        resumo: {
            clientesTotal: tenants.length,
            clientesAtivos: activeTenants.length,
            mrr: Math.round(activeTenants.reduce((s, t) => s + (Number(t.monthly_fee) || 0), 0) * 100) / 100,
            inadimplentes: activeTenants.filter(t => t.payment_status && !['em_dia', 'cortesia'].includes(t.payment_status)).length,
            imoveis: propertiesStats.reduce((s, r) => s + (Number(r.total) || 0), 0),
            leads: leadsStats.reduce((s, r) => s + (Number(r.total) || 0), 0),
            leads30d: leadsStats.reduce((s, r) => s + (Number(r.ultimos_30d) || 0), 0),
            chamadosAbertos: ticketsOpen.length,
        },
        clientesWhiteLabel: tenants,
        imoveisPorStatus: propertiesStats,
        leadsPorStatus: leadsStats,
        leadsUltimos30Dias: leads30d,
        chamadosSuporteAbertos: ticketsOpen,
        catalogoDePlanosDoSite: planCatalog[0] || null,
    };
};

// Operação do app de cada infra: ImobGrowth (tabelas ig_*), Growth Restaurante (GrillFlow) e FightGrowth (FitFlow).
export const APP_OPERATION = {
    [IMOBGROWTH_KEY]: buildImobOperation,
    [GROWTH_RESTAURANTE_KEY]: buildGrillOperation,
    [FIGHTGROWTH_KEY]: buildFitflowOperation,
    [AUTOGROWTH_KEY]: buildAutoOperation,
};

// Como o `resumo` de cada operação vira os KPIs padrão da BU. Sem entrada, vale o formato do ImobGrowth
// (`clientesAtivos`, `clientesTotal`, `inadimplentes`, `leads30d`), em `bu-metrics.js`.
export const APP_KPIS = {
    [GROWTH_RESTAURANTE_KEY]: r => ({
        clientesAtivos: r.restaurantesPagantes,
        clientesTotal: r.restaurantesTotal,
        emTeste: r.emTeste,
        inadimplentes: (Number(r.atrasados) || 0) + (Number(r.expirados) || 0),
        leads30d: null, // GrillFlow não registra leads de venda do produto
    }),
    [FIGHTGROWTH_KEY]: r => ({
        clientesAtivos: r.academiasPagantes,
        clientesTotal: r.academiasTotal,
        emTeste: r.emTeste,
        inadimplentes: r.inadimplentes,
        leads30d: null, // FitFlow não registra leads de venda do produto
    }),
    // Pagantes e pilotos do AutoFlow são marcados à mão (ver `business/infra-clients.js`).
    [AUTOGROWTH_KEY]: r => ({ clientesAtivos: 0, clientesTotal: r.lojasTotal, emTeste: 0, inadimplentes: 0, leads30d: null }),
};

/** Camadas do dossiê, uma por infra (`triforce:infra_ia_<key>`). `only` limita a uma infra. */
export const buildInfraLayers = async (pools, owner, only = null) => {
    const keys = only ? [only].filter(isSystemWorkspaceKey) : Object.keys(SYSTEM_WORKSPACES);
    const layers = [];
    for (const key of keys) {
        const data = await buildInfraSnapshot(pools, owner, key).catch(() => null);
        if (!data) continue;
        const name = SYSTEM_WORKSPACES[key].infraSeed.name;
        layers.push({
            source: `triforce:infra_ia_${key.replace(/-/g, '_')}`,
            label: `Infraestrutura de IA · ${name} (mercado, nichos, dores, personas, marca, oferta, camadas, módulos, precificação, financeiro, tarefas, KPIs, metas e DRE da BU${data.siteDaInfra ? ', texto do site público (todas as páginas)' : ''}${data.operacaoProduto ? ' e operação real do app (clientes e receita)' : ''})`,
            route: `${infraRoute(key)}/mercado`,
            data,
        });
    }
    return layers;
};
