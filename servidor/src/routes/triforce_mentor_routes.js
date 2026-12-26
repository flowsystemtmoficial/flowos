import { requireOwner } from './alinhamento_routes.js';
import { alinhamentoIdentidadeMutations } from './alinhamento_identidade_routes.js';
import { memoryQueries, memoryMutations } from './triforce_memory_routes.js';
import { mentorStorage, mentorBudget, mentorService } from '../mentor/runtime.js';
import { buildHolisticSnapshot } from '../mentor/context.js';
import { alinhamentoPool } from '../db_alinhamento.js';
import { cerebroPool } from '../db_cerebro.js';
import { financeiroPool } from '../db_financeiro.js';
import { pool } from '../db.js';
import { grillPool } from '../db_grill.js';
import { autoPool } from '../db_auto.js';
import { financeiroQueries } from './financeiro_routes.js';
import { businessDataProjection, dataService } from '../infrastructure/data/runtime.js';
import { createInfraActions } from '../mentor/infra-actions.js';
import { infraRoute } from '../mentor/infra-context.js';
import { mentorActionHandlers } from './triforce_mentor_actions.js';
import { platformCostsQueries, platformCostsMutations } from './platform_costs_routes.js';

const owned = operation => async (req, args = {}) => {
    const owner = await requireOwner(req); await mentorStorage.ready(); return operation(owner, args, req);
};

const infraActions = createInfraActions(alinhamentoPool, {
    costs: {
        list: (req, platform) => platformCostsQueries['platform_costs:list'](req, { platform }),
        create: (req, args) => platformCostsMutations['platform_costs:create'](req, args),
    },
});

const executeMentorActions = async (req, owner, actions = [], { infraKey = null } = {}) => {
    const results = [];
    for (const act of actions) {
        const t = String(act?.type || '').trim();
        const p = act?.payload || {};
        try {
            if (t.startsWith('infra_')) {
                // Só o Jarvis travado numa infra executa ações dela (infraKey vem do servidor, já validado).
                if (!infraKey) continue;
                if (t === 'infra_criar_tarefa' && p.titulo) {
                    const tag = `#${infraKey.replace(/-/g, '')}`;
                    const titulo = String(p.titulo).trim();
                    await alinhamentoIdentidadeMutations['alinhamento:addRegistro'](req, { tipo: 'tarefa', data: { titulo: titulo.includes(tag) ? titulo : `${titulo} ${tag}`, diaria: false, vital: Boolean(p.vital), top3: false, prioridade: p.prioridade || 'media', dataPrevista: p.dataPrevista || null, horario: null, tempoEsperado: Number(p.tempoEsperado) || null, primeiroPasso: p.primeiroPasso || null } });
                    results.push({ type: t, label: `✅ Tarefa da infra criada: ${titulo}`, route: `${infraRoute(infraKey)}/tarefas`, title: titulo });
                    continue;
                }
                const done = await infraActions.run(owner, infraKey, t, p, { req });
                if (done) results.push(done);
                continue;
            }
            const handler = mentorActionHandlers[t];
            if (!handler || !handler.guard(p)) continue;
            const done = await handler.run({ req, owner, p, t });
            if (done) results.push(done);
        } catch (err) {
            console.error('[MentorSupremo] Falha ao executar ação', t, err?.message);
            results.push({ type: t, failed: true, label: `⚠️ Não consegui executar "${t}": ${String(err?.message || 'erro inesperado').slice(0, 120)}` });
        }
    }
    return results;
};

const extras = async (req, owner, args) => {
    const records = [];
    const mes = args.question?.match(/\b20\d{2}-(?:0[1-9]|1[0-2])\b/)?.[0] || new Intl.DateTimeFormat('sv-SE', { timeZone: 'America/Sao_Paulo' }).format(new Date()).slice(0, 7);
    try {
        const saidas = await financeiroQueries['financeiro:listSaidas'](req, { mes });
        const entradas = await financeiroQueries['financeiro:listEntradas'](req, { mes });
        records.push({ source: 'financeiro:resumo', label: 'Resumo financeiro calculado', route: '/alinhamento/planner-financeiro', data: { mes, saidas: saidas.resumo, entradas: { totalMes: entradas.totalMes, totalRecebido: entradas.totalRecebido, totalPrevisto: entradas.totalPrevisto } } });

        const qFin = (sql, params) => financeiroPool.query(sql, params).then(r => r.rows).catch(() => []);
        const [contasAgg, histPag, histEnt, catMes, proxMeses, patAgg, invAgg, rendAgg, planAgg] = await Promise.all([
            qFin(`SELECT id, nome, tipo, COALESCE(saldo_atual,0)::float8 AS saldo, COALESCE(limite_credito,0)::float8 AS limite, COALESCE(investido,0)::float8 AS investido, ativa FROM fin_contas WHERE owner_email=$1 ORDER BY ativa DESC, nome`, [owner]),
            qFin(`SELECT to_char(competencia, 'YYYY-MM') AS mes, COALESCE(SUM(valor),0)::float8 AS total_pago, COUNT(*)::int AS qtd FROM fin_expense_payments WHERE owner_email=$1 AND competencia >= (date_trunc('month', CURRENT_DATE) - INTERVAL '3 months')::date GROUP BY 1 ORDER BY 1 DESC`, [owner]),
            qFin(`SELECT to_char(data, 'YYYY-MM') AS mes, COALESCE(SUM(valor),0)::float8 AS total_entradas, COALESCE(SUM(CASE WHEN recebido THEN valor ELSE 0 END),0)::float8 AS recebido FROM fin_incomes WHERE owner_email=$1 AND data >= (date_trunc('month', CURRENT_DATE) - INTERVAL '3 months')::date GROUP BY 1 ORDER BY 1 DESC`, [owner]),
            qFin(`SELECT categoria, COALESCE(subcategoria,'Geral') AS subcategoria, COALESCE(lifestyle_atual,'essencial') AS lifestyle, COALESCE(SUM(valor_mensal),0)::float8 AS total, COUNT(*)::int AS qtd FROM fin_expenses WHERE owner_email=$1 AND to_char(COALESCE(proximo_vencimento, data_vencimento), 'YYYY-MM') = $2 GROUP BY 1,2,3 ORDER BY total DESC`, [owner, mes]),
            qFin(`SELECT to_char(m, 'YYYY-MM') AS mes, COALESCE(SUM(e.valor_mensal),0)::float8 AS previsto_comprometido FROM generate_series(date_trunc('month', CURRENT_DATE) + INTERVAL '1 month', date_trunc('month', CURRENT_DATE) + INTERVAL '3 months', INTERVAL '1 month') m LEFT JOIN fin_expenses e ON e.owner_email=$1 AND (e.recorrencia='mensal' OR (e.parcelado=TRUE AND to_char(COALESCE(e.proximo_vencimento, e.data_vencimento), 'YYYY-MM') >= to_char(m, 'YYYY-MM'))) GROUP BY 1 ORDER BY 1`, [owner]),
            qFin(`SELECT COALESCE(SUM(valor),0)::float8 AS total_ativos, COUNT(*)::int AS qtd FROM fin_ativos_caixa WHERE owner_email=$1 AND COALESCE(ativo,TRUE)=TRUE`, [owner]),
            qFin(`SELECT COALESCE(SUM(valor_atual),0)::float8 AS total_investido, COUNT(*)::int AS qtd FROM fin_investments WHERE owner_email=$1`, [owner]),
            qFin(`SELECT COALESCE(SUM(valor_mensal),0)::float8 AS renda_passiva_mensal, COUNT(*)::int AS qtd FROM fin_rendimentos_ativos WHERE owner_email=$1`, [owner]),
            qFin(`SELECT COALESCE(SUM(valor),0)::float8 AS total_planejado, COALESCE(SUM(total_economizado),0)::float8 AS total_economizado, COUNT(*) FILTER (WHERE COALESCE(concluido,FALSE)=FALSE)::int AS em_andamento FROM fin_planejamentos WHERE owner_email=$1`, [owner]),
        ]);
        const saldoTotalContas = Math.round(contasAgg.filter(c => c.ativa !== false).reduce((s, c) => s + c.saldo, 0) * 100) / 100;
        records.push({
            source: 'financeiro:analytics',
            label: 'Analytics Financeiro Multi-Mês (Contas, Categorias, Histórico e Projeção)',
            route: '/alinhamento/relatorios',
            data: {
                mesReferencia: mes,
                saldoTotalContas,
                contas: contasAgg,
                historicoUltimos3Meses: { pagamentos: histPag, entradas: histEnt },
                gastosPorCategoriaMes: catMes,
                projecaoProximos3Meses: proxMeses,
                patrimonio: patAgg[0] || null,
                investimentos: invAgg[0] || null,
                rendimentosAtivos: rendAgg[0] || null,
                planejamentos: planAgg[0] || null,
            },
        });
    } catch { }
    try {
        const connections = await businessDataProjection(owner);
        records.push({ source: 'business:fontes', label: 'Conexões das infraestruturas', route: '/alinhamento/business', data: connections });
        for (const connection of connections.filter(row => ['ready', 'syncing', 'stale'].includes(row.state)).slice(0, 3)) {
            const overview = await dataService.overview(owner, { infrastructure_id: connection.infrastructure_id });
            if (!overview.connection?.authorized) continue;
            records.push({ source: `business:memoria:${connection.id}`, label: `Memória de ${connection.organization_name}`, route: '/alinhamento/business', data: { ct: connection.organization_name, last_sync_at: connection.last_sync_at, counts: overview.counts, memory: overview.memory.slice(0, 5).map(({ title, content, evidence }) => ({ title, content, evidence })) } });
        }
    } catch { }
    try {
        const qSafe = (p, sql, params = []) => p.query(sql, params).then(r => r.rows[0] || {}).catch(() => ({}));
        const [bioAgg, sentInv, grillToday, autoDue, clLeads] = await Promise.all([
            qSafe(pool, "SELECT COUNT(*)::int AS sites, COALESCE(SUM(views_count),0)::int AS views, COALESCE(SUM(clicks_count),0)::int AS clicks FROM bioflow_sites WHERE active=TRUE"),
            qSafe(pool, "SELECT COUNT(*) FILTER (WHERE status='overdue')::int AS faturas_vencidas, COALESCE(SUM(amount) FILTER (WHERE status='overdue'),0)::float8 AS valor_vencido FROM gt_invoices"),
            qSafe(grillPool, "SELECT COUNT(*)::int AS vendas_hoje, COALESCE(SUM(total),0)::float8 AS receita_hoje FROM grill_sales WHERE status='closed' AND created_at::date=CURRENT_DATE"),
            qSafe(autoPool, "SELECT COUNT(*) FILTER (WHERE status='pending' AND due_date<CURRENT_DATE)::int AS parcelas_vencidas FROM auto_vehicle_installments"),
            qSafe(pool, "SELECT COUNT(*)::int AS leads_7d FROM cl_property_leads WHERE created_at>=NOW()-INTERVAL '7 days'"),
        ]);
        records.push({
            source: 'plataformas:briefing_rapido',
            label: 'Pulso Executivo Multi-App (BioFlow, Sentinela, GrillFlow, AutoFlow, CorretorLink)',
            route: '/alinhamento/operacao/plataformas/bioflow',
            data: { bioflow: bioAgg, sentinela: sentInv, grillflowHoje: grillToday, autoflow: autoDue, corretorLink: clLeads },
        });
    } catch { }
    return records;
};

export const mentorQueries = {
    ...memoryQueries,
    'ai:triforceMentorStatus': owned(owner => mentorBudget.status(owner)),
    'ai:triforceMentorAnalytics': owned((owner, args) => mentorBudget.analytics(owner, args?.days)),
    'ai:triforceMentorSessions': owned(owner => mentorStorage.sessions(owner)),
    'ai:triforceMentorMessages': owned((owner, args) => mentorStorage.messages(owner, args)),
    'ai:triforceDossieSupremo': owned(async (owner, args, req) => {
        const snapshot = await buildHolisticSnapshot({ alinhamento: alinhamentoPool, cerebro: cerebroPool, financeiro: financeiroPool }, owner);
        const ext = await extras(req, owner, { question: '' });
        return { at: new Date().toISOString(), camadas: [...snapshot, ...ext] };
    }),
};
export const mentorMutations = {
    ...memoryMutations,
    'ai:triforceMentorCreate': owned((owner, args) => mentorStorage.create(owner, args)),
    'ai:triforceMentorDeleteMessages': owned((owner, args) => mentorStorage.removeMessages(owner, args)),
    'ai:triforceMentorDelete': owned((owner, args) => mentorStorage.remove(owner, args)),
};
export const mentorActions = {
    'ai:triforceMentorAsk': owned((owner, args, req) => mentorService.ask(
        owner,
        args,
        focus => extras(req, owner, { ...args, focus }),
        (actions, ctx) => executeMentorActions(req, owner, actions, ctx),
    )),
};

export const mentorStreamHandler = async (req, res) => {
    let owner;
    try {
        owner = await requireOwner(req);
        await mentorStorage.ready();
    } catch (err) {
        return res.status(err?.statusCode || 401).json({ error: err?.message || 'Não autorizado.' });
    }
    res.setHeader('Content-Type', 'text/event-stream; charset=utf-8');
    res.setHeader('Cache-Control', 'no-cache, no-transform');
    res.setHeader('Connection', 'keep-alive');
    // Sem isto o Nginx segura o texto e entrega tudo de uma vez.
    res.setHeader('X-Accel-Buffering', 'no');
    res.flushHeaders?.();
    const send = (payload) => {
        if (!res.writableEnded) res.write(`data: ${JSON.stringify(payload)}\n\n`);
    };
    try {
        const args = req.body || {};
        const result = await mentorService.ask(
            owner,
            args,
            focus => extras(req, owner, { ...args, focus }),
            (actions, ctx) => executeMentorActions(req, owner, actions, ctx),
            (partialText) => send({ type: 'delta', text: partialText }),
        );
        send({ type: 'done', result });
    } catch (err) {
        send({ type: 'error', error: err?.message || 'Erro ao processar resposta do Jarvis.', kind: err?.kind || 'unknown', retryable: err?.retryable !== false });
    } finally {
        if (!res.writableEnded) res.end();
    }
};
