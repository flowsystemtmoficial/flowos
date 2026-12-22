import { FGA_LATE_GRACE_DAYS, isFgaManagedCt } from '../fitflow_ct_rules.js';

// Operação real do FitFlow vista como o "app" do FightGrowth: cada organização é uma academia cliente,
// com contrato, situação de pagamento e número de alunos. Sem dados pessoais dos alunos.
const qSafe = async (pool, sql, params = []) => pool ? pool.query(sql, params).then(r => r.rows || []).catch(() => []) : [];
const round2 = n => Math.round((Number(n) || 0) * 100) / 100;

export const buildFitflowOperation = async ({ fitflow }) => {
    const [orgs, late, members, app] = await Promise.all([
        qSafe(fitflow, 'SELECT * FROM organizations ORDER BY created_at DESC LIMIT 200'),
        qSafe(fitflow, `SELECT DISTINCT organization_id AS id FROM fit_invoices
            WHERE invoice_type='monthly' AND status='pending' AND due_date < NOW() - make_interval(days => $1)`, [FGA_LATE_GRACE_DAYS]),
        qSafe(fitflow, 'SELECT organization_id AS id,COUNT(*)::int AS total FROM members GROUP BY organization_id'),
        qSafe(fitflow, 'SELECT organization_id AS id,MAX(last_seen_at)::text AS visto_em FROM fit_app_clients GROUP BY organization_id'),
    ]);
    const lateIds = new Set(late.map(r => String(r.id)));
    const membersBy = new Map(members.map(r => [String(r.id), r.total]));
    const appBy = new Map(app.map(r => [String(r.id), r.visto_em]));

    const academias = orgs.filter(isFgaManagedCt).map(o => {
        const situacao = o.lifecycle_status || 'active';
        // Mesma regra do MRR do painel do FitFlow (getFitflowBillingDashboard): contrato de conta ativa ou em piloto.
        const vigente = ['active', 'pilot'].includes(situacao) && o.status === 'active';
        return {
            slug: o.slug || o.subdomain,
            nome: o.name,
            criadoEm: o.created_at,
            plano: o.platform_plan || 'basico',
            situacao,
            mensalidade: vigente ? round2((o.contracted_monthly_cents || 0) / 100) : 0,
            vigente,
            inadimplente: vigente && lateIds.has(String(o.id)),
            alunos: membersBy.get(String(o.id)) || 0,
            alunosNoAppEm: appBy.get(String(o.id)) || null,
        };
    });

    return {
        resumo: {
            academiasTotal: academias.length,
            academiasPagantes: academias.filter(a => a.mensalidade > 0).length,
            emTeste: academias.filter(a => a.vigente && a.situacao === 'pilot').length,
            inadimplentes: academias.filter(a => a.inadimplente).length,
            mrr: round2(academias.reduce((sum, a) => sum + a.mensalidade, 0)),
            alunos: academias.reduce((sum, a) => sum + a.alunos, 0),
        },
        academias,
        observacao: 'MRR = soma do valor contratado das academias ativas ou em piloto. Parceria, pausa e conta sem valor contratado entram com zero.',
    };
};
