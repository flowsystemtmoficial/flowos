import { createBusinessService } from '../business/service.js';
import { createSalesFunnelService } from '../business/sales-funnels.js';
import { IMOBGROWTH_KEY, SYSTEM_WORKSPACES, isSystemWorkspaceKey } from '../business/system-workspace.js';

// Camadas que só o Jarvis travado numa infra lê: funis, manuais, mapa mental e, no ImobGrowth, o resto da
// operação do app e a prospecção. Cada assunto é uma camada: se uma estourar o limite, as outras entram.
// `sanitizeMentorData` corta texto em 1.800 caracteres e resume além de 5 níveis: aqui vai tudo achatado.
const qSafe = async (pool, sql, params = []) => pool ? pool.query(sql, params).then(r => r.rows || []).catch(() => []) : [];
const BLOCO = 1700;
const blocos = texto => {
    const t = String(texto || '').trim();
    return Array.from({ length: Math.ceil(t.length / BLOCO) }, (_, i) => t.slice(i * BLOCO, (i + 1) * BLOCO));
};

const etapaEmTexto = (e, i) => [
    `${i + 1}. ${e.nome}`,
    e.medida && `mede: ${e.medida}`,
    e.taxa != null && `conversão esperada: ${e.taxa}%`,
    e.real != null && `real: ${e.real}`,
    `dia ${e.dias || 0}`,
    e.venda && 'etapa da venda',
    e.lead && 'capta lead',
    e.checklist?.length && `checklist: ${e.checklist.map(c => `[${c.ok ? 'x' : ' '}] ${c.t}`).join('; ')}`,
    e.notas && `notas: ${e.notas}`,
].filter(Boolean).join(' | ').slice(0, BLOCO);

const funilResumo = ({ etapas, id, infra, updatedAt, proximoId, ...f }) => ({ ...f, etapas: (etapas || []).map(etapaEmTexto) });

const funis = async (aln, owner, key) => {
    const todos = await createSalesFunnelService(aln).list(owner).catch(() => []);
    const daInfra = todos.filter(f => f.kind === 'funil' && f.infra === key).slice(0, 30);
    const modelos = todos.filter(f => f.kind === 'modelo').slice(0, 10);
    return { funis: daInfra.map(funilResumo), estrategiasProprias: modelos.map(funilResumo) };
};

const manuais = async (aln, owner, key) => {
    const infra = (await qSafe(aln, 'SELECT id FROM aln_business_infrastructures WHERE owner_email=$1 AND system_key=$2 LIMIT 1', [owner, key]))[0];
    if (!infra) return null;
    const data = await createBusinessService(aln).list(owner).catch(() => null);
    if (!data) return null;
    const m = (data.manuals || []).find(r => String(r.infrastructure_id) === String(infra.id)) || {};
    return {
        vendas: blocos(m.sales_script),
        onboarding: blocos(m.onboarding_plan),
        suporte: blocos(m.support_manual),
        juridico: blocos(m.legal_checklist),
    };
};

/** Árvore do mapa em linhas indentadas. */
const mapaEmLinhas = data => {
    const nodes = new Map((data?.nodes || []).map(n => [n.id, n]));
    const filhos = new Map();
    const comPai = new Set();
    for (const e of data?.edges || []) {
        if (!filhos.has(e.from)) filhos.set(e.from, []);
        filhos.get(e.from).push(e.to);
        comPai.add(e.to);
    }
    const linhas = [];
    const vistos = new Set();
    const andar = (id, nivel) => {
        const n = nodes.get(id);
        if (!n || vistos.has(id) || linhas.length >= 600) return;
        vistos.add(id);
        const itens = (n.bullets || []).length ? ` (${n.bullets.join('; ')})` : '';
        linhas.push(`${'  '.repeat(nivel)}- ${n.text || ''}${itens}`.slice(0, 400));
        for (const filho of filhos.get(id) || []) andar(filho, nivel + 1);
    };
    for (const id of nodes.keys()) if (!comPai.has(id)) andar(id, 0);
    return linhas;
};

const mapaMental = async (aln, owner, key) => {
    const rows = await qSafe(aln, `SELECT title,data,updated_at::text AS atualizado_em FROM aln_mind_maps
        WHERE owner_email=$1 AND data->>'source'=$2 ORDER BY updated_at DESC LIMIT 1`, [owner, `infra:${key}`]);
    const mapa = rows[0];
    return mapa ? { titulo: mapa.title, atualizadoEm: mapa.atualizado_em, topicos: mapaEmLinhas(mapa.data) } : null;
};

// Telas "Operação" e "Banco de dados" do ImobGrowth que o dossiê principal não traz. Sem telefone, e-mail nem login.
const operacaoImob = async guard => {
    const [faturas, faturasRecentes, equipe, propostas, propostasRecentes, tarefas, posts, metas, usoIa] = await Promise.all([
        qSafe(guard, 'SELECT reference_month,status,COUNT(*)::int AS total,COALESCE(SUM(amount),0)::float8 AS valor FROM ig_invoices GROUP BY 1,2 ORDER BY 1 DESC LIMIT 36'),
        qSafe(guard, `SELECT t.name AS cliente,i.reference_month,i.amount::float8 AS valor,i.status,i.due_date::text AS vencimento,i.paid_at::text AS pago_em
            FROM ig_invoices i JOIN ig_tenants t ON t.id=i.tenant_id ORDER BY i.due_date DESC LIMIT 60`),
        qSafe(guard, `SELECT t.name AS cliente,COUNT(*)::int AS membros,COUNT(*) FILTER (WHERE m.in_rotation)::int AS na_roleta
            FROM ig_members m JOIN ig_tenants t ON t.id=m.tenant_id GROUP BY t.name ORDER BY 2 DESC LIMIT 100`),
        qSafe(guard, 'SELECT kind,status,COUNT(*)::int AS total,COALESCE(SUM(amount),0)::float8 AS valor FROM ig_proposals GROUP BY 1,2'),
        qSafe(guard, `SELECT t.name AS cliente,p.title AS imovel,x.kind,x.amount::float8 AS valor,x.status,x.created_at::text AS criada_em
            FROM ig_proposals x JOIN ig_tenants t ON t.id=x.tenant_id LEFT JOIN ig_properties p ON p.id=x.property_id ORDER BY x.created_at DESC LIMIT 40`),
        qSafe(guard, `SELECT t.name AS cliente,COUNT(*) FILTER (WHERE k.done_at IS NULL)::int AS abertas,
            COUNT(*) FILTER (WHERE k.done_at IS NULL AND k.due_at<NOW())::int AS atrasadas,COUNT(*) FILTER (WHERE k.done_at IS NOT NULL)::int AS concluidas
            FROM ig_tasks k JOIN ig_tenants t ON t.id=k.tenant_id GROUP BY t.name ORDER BY 2 DESC LIMIT 100`),
        qSafe(guard, `SELECT t.name AS cliente,p.kind,p.title,p.published,p.published_at::text AS publicado_em
            FROM ig_posts p JOIN ig_tenants t ON t.id=p.tenant_id ORDER BY p.created_at DESC LIMIT 40`),
        qSafe(guard, `SELECT t.name AS cliente,g.month::text AS mes,g.captures,g.sales,g.clients,g.visits,g.proposals
            FROM ig_goals g JOIN ig_tenants t ON t.id=g.tenant_id ORDER BY g.month DESC LIMIT 60`),
        qSafe(guard, `SELECT t.name AS cliente,u.kind,COUNT(*)::int AS usos FROM ig_ai_usage u JOIN ig_tenants t ON t.id=u.tenant_id
            WHERE u.created_at>=NOW()-INTERVAL '30 days' GROUP BY 1,2 ORDER BY 3 DESC LIMIT 60`),
    ]);
    return {
        faturasPorMes: faturas, faturasRecentes, equipePorCliente: equipe, propostasPorStatus: propostas, propostasRecentes,
        tarefasPorCliente: tarefas, conteudosDosSites: posts, metasDasImobiliarias: metas, usoDeIa30Dias: usoIa,
    };
};

// Prospecção do próprio ImobGrowth (funil de vendas do banco de dados e extração do Google Maps).
const prospeccaoImob = async guard => {
    const onde = "FROM gt_leads WHERE product_id='imobgrowth'";
    const [total, porStatus, porCidade, porOrigem, recentes] = await Promise.all([
        qSafe(guard, `SELECT COUNT(*)::int AS total ${onde}`),
        qSafe(guard, `SELECT status,COUNT(*)::int AS total ${onde} GROUP BY 1 ORDER BY 2 DESC LIMIT 30`),
        qSafe(guard, `SELECT city AS cidade,COUNT(*)::int AS total ${onde} GROUP BY 1 ORDER BY 2 DESC LIMIT 60`),
        qSafe(guard, `SELECT source AS origem,niche AS nicho,COUNT(*)::int AS total ${onde} GROUP BY 1,2 ORDER BY 3 DESC LIMIT 60`),
        qSafe(guard, `SELECT name AS nome,city AS cidade,niche AS nicho,status,source AS origem,google_rating::float8 AS nota_google,
            next_action_date::text AS proxima_acao,created_at::text AS criado_em ${onde} ORDER BY created_at DESC LIMIT 80`),
    ]);
    return { total: total[0]?.total || 0, porStatus, porCidade, porOrigemENicho: porOrigem, recentes };
};

export const buildInfraExtras = async (pools, owner, key) => {
    if (!isSystemWorkspaceKey(key)) return [];
    const aln = pools.alinhamento;
    const name = SYSTEM_WORKSPACES[key].infraSeed.name;
    const base = `/alinhamento/operacao/infra-ia/${key}`;
    const partes = [
        ['funis', 'Funis de venda', 'funil-de-vendas', () => funis(aln, owner, key)],
        ['manuais', 'Manuais (vendas, onboarding, suporte e jurídico)', 'manuais', () => manuais(aln, owner, key)],
        ['mapa_mental', 'Mapa mental estratégico', 'mapa-mental', () => mapaMental(aln, owner, key)],
        ...(key === IMOBGROWTH_KEY ? [
            ['operacao_app', 'Operação do app (faturas, equipe, propostas, tarefas, conteúdos, metas e uso de IA)', 'usuarios', () => operacaoImob(pools.guardian)],
            ['prospeccao', 'Prospecção (funil de leads e Google Maps)', 'extracao-maps', () => prospeccaoImob(pools.guardian)],
        ] : []),
    ];
    const layers = await Promise.all(partes.map(async ([id, label, rota, load]) => {
        const data = await load().catch(() => null);
        return data && {
            source: `triforce:infra_ia_${key.replace(/-/g, '_')}_${id}`,
            label: `Infraestrutura de IA · ${name} · ${label}`,
            route: `${base}/${rota}`,
            data,
        };
    }));
    return layers.filter(Boolean);
};
