import { isSystemWorkspaceKey, SYSTEM_WORKSPACES } from './system-workspace.js';
import { APP_KPIS, APP_OPERATION, INFRA_TASK_MATCH, infraTaskPatterns } from '../mentor/infra-context.js';
import { listarClientes, kpisDeClientes, lerCorrecoes } from './infra-clients.js';

// Métricas padrão de uma BU (infraestrutura de IA): mesmo contrato para ImobGrowth e Growth Restaurante.
// Receita recorrente (MRR) vem do app da BU; custo mensal, de `fga_platform_costs` (a tela Financeiro › Custos);
// o DRE mensal é o caixa realizado de `aln_business_finance`. Nada é inventado: sem dado, o campo vem 0/null.
const qSafe = async (pool, sql, params = []) => pool ? pool.query(sql, params).then(r => r.rows || []).catch(() => []) : [];
const round2 = n => Math.round((Number(n) || 0) * 100) / 100;
const num = v => Number(v) || 0;

/** Converte o `resumo` do app de cada BU para os KPIs padrão. */
export const normalizeOperation = (key, resumo) => {
    const r = resumo || {};
    const k = APP_KPIS[key]
        ? APP_KPIS[key](r)
        : { clientesAtivos: r.clientesAtivos, clientesTotal: r.clientesTotal, emTeste: null, inadimplentes: r.inadimplentes, leads30d: num(r.leads30d) };
    return {
        mrr: round2(r.mrr),
        clientesAtivos: num(k.clientesAtivos),
        clientesTotal: num(k.clientesTotal),
        emTeste: k.emTeste === null ? null : num(k.emTeste),
        inadimplentes: num(k.inadimplentes),
        leads30d: k.leads30d,
    };
};

/**
 * Custo mensal equivalente dos custos ativos da BU: mensal vale o valor, anual divide por 12, único/setup fica fora.
 * Custo ligado a várias plataformas (`platform` + `platforms`) é rateado em partes iguais entre elas,
 * para o total das BUs não contar o mesmo gasto duas vezes.
 */
export const monthlyCostFrom = rows => round2((rows || []).reduce((sum, c) => {
    if (c.ativo === false) return sum;
    const donos = new Set([c.platform, ...(Array.isArray(c.platforms) ? c.platforms : [])].map(p => String(p || '').trim().toLowerCase()).filter(Boolean));
    const parte = 1 / Math.max(1, donos.size);
    const rec = String(c.recorrencia || 'mensal');
    if (rec === 'mensal') return sum + num(c.valor) * parte;
    if (rec === 'anual') return sum + (num(c.valor) / 12) * parte;
    return sum;
}, 0));

export const TARGET_METRICS = ['mrr', 'clientesAtivos', 'margemMensal', 'leads30d'];
export const BU_STAGES = ['ideia', 'validacao', 'tracao', 'escala'];

/** Realizado × meta. `hoje` em 'YYYY-MM-DD'. Meta sem valor realizado (métrica nula) fica sem progresso. */
export const evaluateTargets = (targets, kpis, hoje) => (targets || []).map(t => {
    const alvo = num(t.target);
    const raw = kpis?.[t.metric];
    const realizado = raw == null ? null : num(raw);
    const due = String(t.due_on || '').slice(0, 10);
    const atingida = realizado != null && alvo > 0 && realizado >= alvo;
    return {
        id: t.id, metric: t.metric, alvo, realizado, dueOn: due, note: t.note || '',
        progressoPct: realizado == null || alvo <= 0 ? null : Math.max(0, round2((realizado / alvo) * 100)),
        atingida,
        atrasada: !atingida && due !== '' && due < hoje,
    };
});

/** Soma as BUs para o painel consolidado. */
export const consolidate = list => {
    const ok = (list || []).filter(Boolean);
    const sum = f => round2(ok.reduce((s, m) => s + num(f(m)), 0));
    return {
        bus: ok.length,
        mrr: sum(m => m.kpis.mrr),
        custoMensal: sum(m => m.kpis.custoMensal),
        margemMensal: sum(m => m.kpis.margemMensal),
        clientesAtivos: sum(m => m.kpis.clientesAtivos),
        inadimplentes: sum(m => m.kpis.inadimplentes),
        tarefasAtrasadas: sum(m => m.kpis.tarefasAtrasadas),
        metasAtrasadas: ok.reduce((s, m) => s + (m.metas || []).filter(t => t.atrasada).length, 0),
    };
};

/** Últimos `n` meses (do mais antigo ao atual) com entradas e saídas realizadas; meses sem lançamento vêm zerados. */
export const buildDre = (rows, now = new Date(), n = 6) => {
    const byMonth = new Map((rows || []).map(r => [String(r.mes).slice(0, 7), r]));
    const out = [];
    for (let i = n - 1; i >= 0; i--) {
        const d = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth() - i, 1));
        const mes = d.toISOString().slice(0, 7);
        const r = byMonth.get(mes);
        const receita = round2(r?.receita), custo = round2(r?.custo);
        out.push({ mes, receita, custo, resultado: round2(receita - custo) });
    }
    return out;
};

/** Margem mensal estimada = MRR − custo mensal. `margemPct` é null sem receita (evita dividir por zero). */
export const marginOf = (mrr, custoMensal) => {
    const margem = round2(mrr - custoMensal);
    return { margemMensal: margem, margemPct: mrr > 0 ? round2((margem / mrr) * 100) : null };
};

/** Mensalidade média dos pagantes; sem pagante, a dos pilotos com valor. null = sem preço de referência. */
export const averageTicket = clientes => {
    for (const tipo of ['pagante', 'piloto']) {
        const valores = (clientes || []).filter(c => c.tipo === tipo && c.mensalidade > 0).map(c => c.mensalidade);
        if (valores.length) return round2(valores.reduce((s, v) => s + v, 0) / valores.length);
    }
    return null;
};

const loadTasks = async (aln, owner, key, infraId) => {
    const sql = vinculo => `SELECT COUNT(*)::int AS abertas,
        COUNT(*) FILTER (WHERE data_prevista < CURRENT_DATE)::int AS atrasadas
        FROM aln_tasks t WHERE owner_email=$1 AND feita_em IS NULL AND COALESCE(status,'')<>'cancelado' AND (${vinculo})`;
    const patterns = infraTaskPatterns(key);
    if (infraId) {
        try {
            const r = await aln.query(sql(`t.infrastructure_id=$3::uuid OR (t.infrastructure_id IS NULL AND ${INFRA_TASK_MATCH})`), [owner, patterns, infraId]);
            return r.rows[0] || {};
        } catch { /* coluna ainda não existe: cai no texto */ }
    }
    return (await qSafe(aln, sql(INFRA_TASK_MATCH), [owner, patterns]))[0] || {};
};

/**
 * KPIs, DRE mensal e tarefas de uma BU. `pools`: { alinhamento, guardian, grillflow }
 * (`guardian` = db.js, onde fica `fga_platform_costs`). `operacao` (opcional) reaproveita a operação do app já lida.
 */
export const buildBuMetrics = async (pools, owner, key, now = new Date(), { operacao: operacaoPronta } = {}) => {
    if (!isSystemWorkspaceKey(key)) return null;
    const aln = pools.alinhamento;
    const infra = (await qSafe(aln, 'SELECT id FROM aln_business_infrastructures WHERE owner_email=$1 AND system_key=$2 LIMIT 1', [owner, key]))[0];
    const infraId = infra?.id ? String(infra.id) : null;

    const [operacao, custos, ledger, tarefas, metasRows, perfil] = await Promise.all([
        operacaoPronta !== undefined ? operacaoPronta : (APP_OPERATION[key] ? APP_OPERATION[key](pools).catch(() => null) : null),
        qSafe(pools.guardian,'SELECT platform,platforms,valor,recorrencia,ativo FROM fga_platform_costs WHERE LOWER(platform)=$1 OR $1 = ANY(platforms)', [key]),
        infraId ? qSafe(aln, `SELECT to_char(date_trunc('month',occurred_on),'YYYY-MM') AS mes,
            COALESCE(SUM(amount) FILTER (WHERE kind='entrada'),0)::float8 AS receita,
            COALESCE(SUM(amount) FILTER (WHERE kind='saida'),0)::float8 AS custo
            FROM aln_business_finance WHERE owner_email=$1 AND infrastructure_id=$2 AND status='realizado'
            AND occurred_on >= date_trunc('month', $3::date) - INTERVAL '5 months' GROUP BY 1`, [owner, infraId, now.toISOString().slice(0, 10)]) : [],
        loadTasks(aln, owner, key, infraId),
        infraId ? qSafe(aln, 'SELECT id,metric,target::float8 AS target,due_on::text AS due_on,note FROM aln_business_targets WHERE owner_email=$1 AND infrastructure_id=$2 ORDER BY due_on', [owner, infraId]) : [],
        infraId ? qSafe(aln, 'SELECT responsible,stage FROM aln_business_infrastructures WHERE owner_email=$1 AND id=$2', [owner, infraId]) : [],
    ]);

    // Pagantes, pilotos e MRR saem da lista de clientes (com as correções manuais), quando o app foi lido.
    const clientes = listarClientes(key, operacao, await lerCorrecoes(aln, owner, key));
    const op = { ...normalizeOperation(key, operacao?.resumo), ...(clientes ? kpisDeClientes(clientes) : {}) };
    const custoMensal = monthlyCostFrom(custos);
    const kpis = {
        ...op,
        custoMensal,
        ...marginOf(op.mrr, custoMensal),
        tarefasAbertas: num(tarefas.abertas),
        tarefasAtrasadas: num(tarefas.atrasadas),
    };
    return {
        key,
        nome: SYSTEM_WORKSPACES[key].infraSeed.name,
        perfil: { responsavel: perfil[0]?.responsible || '', estagio: perfil[0]?.stage || 'ideia' },
        metas: evaluateTargets(metasRows, kpis, now.toISOString().slice(0, 10)),
        geradoEm: now.toISOString(),
        temOperacao: !!operacao,
        kpis,
        ticketMedio: averageTicket(clientes),
        dre: buildDre(ledger, now),
        observacao: 'MRR vem do app da BU; custo mensal, dos custos ativos em Financeiro › Custos (anual ÷ 12, único fora). DRE = caixa realizado do ledger da infraestrutura.',
    };
};

/** Painel consolidado: métricas de cada BU lado a lado e os totais. */
export const buildBuOverview = async (pools, owner, now = new Date()) => {
    const bus = (await Promise.all(Object.keys(SYSTEM_WORKSPACES).map(k => buildBuMetrics(pools, owner, k, now).catch(() => null)))).filter(Boolean);
    return { bus, total: consolidate(bus), geradoEm: now.toISOString() };
};
