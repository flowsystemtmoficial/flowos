import { GRILL_PLAN_AMOUNT, grillPlanKeyFromEnum } from '../grill_plans.js';
import { currentGrillPrices } from '../grill/plan_prices.js';

// Operação real do GrillFlow vista como o "app" do Growth Restaurante: cada organização é um restaurante
// cliente, com plano, situação de pagamento e uso (vendas). Sem dados pessoais dos clientes finais.
// Consultas em pools separados (grillflow = db_grillflow; guardian = banco global com auth_users/gt_*).
const qSafe = async (pool, sql, params = []) => pool ? pool.query(sql, params).then(r => r.rows || []).catch(() => []) : [];
const round2 = n => Math.round((Number(n) || 0) * 100) / 100;

/**
 * Situação de pagamento do restaurante.
 * - em_dia: já pagou alguma fatura GrillFlow e o acesso ainda vale
 * - atrasado: já pagou, mas o acesso venceu
 * - teste: nunca pagou e o período de teste ainda vale
 * - expirado: nunca pagou e o teste acabou (ou sem dono cadastrado)
 */
export const classifyPayment = ({ jaPagou, paidUntil }, now = Date.now()) => {
    const until = paidUntil ? new Date(paidUntil).getTime() : null;
    const valid = until != null && until >= now;
    if (jaPagou) return valid ? 'em_dia' : 'atrasado';
    return valid ? 'teste' : 'expirado';
};

/** Valor mensal do plano do restaurante (0 se o plano não for reconhecido). */
export const monthlyFeeFor = (planEnum, prices = GRILL_PLAN_AMOUNT) => {
    const key = grillPlanKeyFromEnum(planEnum) || 'basic';
    return prices[key] || 0;
};

/**
 * Aplica os ajustes manuais do admin (Gerenciar restaurante) sobre o que foi derivado das faturas/plano:
 * situação de pagamento forçada e mensalidade negociada. Sem ajuste, vale o cálculo automático.
 */
export const applyBillingOverrides = ({ pagamento, mensalidade }, org = {}) => {
    const override = org.payment_override || null;
    const custom = org.billing_monthly_fee;
    return {
        pagamento: override || pagamento,
        mensalidade: custom !== null && custom !== undefined && Number.isFinite(Number(custom)) ? Number(custom) : mensalidade,
    };
};

// Lê as organizações com as colunas de gestão; se elas ainda não existem (deploy em andamento), cai no básico.
const loadOrgs = async grillflow => {
    if (!grillflow) return [];
    const rich = await grillflow
        .query(`SELECT id,name,slug,app_name,created_at::text AS created_at,status,payment_override,billing_monthly_fee::float8 AS billing_monthly_fee
                FROM organizations ORDER BY created_at DESC LIMIT 200`)
        .then(r => r.rows || [])
        .catch(() => null);
    if (rich) return rich;
    return qSafe(grillflow, 'SELECT id,name,slug,app_name,created_at::text AS created_at FROM organizations ORDER BY created_at DESC LIMIT 200');
};

export const buildGrillOperation = async ({ grillflow, guardian }) => {
    // Painel, não cobrança: sem conseguir ler o publicado, mostra a tabela fixa.
    const prices = await currentGrillPrices(grillflow).catch(() => GRILL_PLAN_AMOUNT);
    const [orgs, sales, menu, customers, receivables, owners, devices] = await Promise.all([
        loadOrgs(grillflow),
        qSafe(grillflow, `SELECT organization_slug AS slug,COUNT(*)::int AS vendas_30d,COALESCE(SUM(total),0)::float8 AS receita_30d,
            MAX(created_at)::text AS ultima_venda
            FROM grill_sales WHERE status='closed' AND created_at>=NOW()-INTERVAL '30 days' GROUP BY organization_slug`),
        qSafe(grillflow, 'SELECT organization_slug AS slug,COUNT(*)::int AS total FROM grill_menu_items WHERE ativo=TRUE GROUP BY organization_slug'),
        qSafe(grillflow, 'SELECT organization_slug AS slug,COUNT(*)::int AS total FROM grill_customers WHERE active=TRUE GROUP BY organization_slug'),
        qSafe(grillflow, "SELECT organization_slug AS slug,COUNT(*)::int AS qtd,COALESCE(SUM(amount),0)::float8 AS total FROM grill_accounts_receivable WHERE status='open' GROUP BY organization_slug"),
        // Dono de cada restaurante: plano e validade do acesso ficam em auth_users (um registro por usuário; vale o mais recente por org).
        qSafe(guardian, `SELECT DISTINCT ON (u.organization_slug) u.organization_slug AS slug,u.grill_os_plan,u.grill_os_paid_until::text AS paid_until,
            EXISTS (SELECT 1 FROM gt_invoices i JOIN gt_clients c ON c.id=i.client_id
                    WHERE c.email=u.email AND i.status='paid' AND i.notes LIKE 'grillflow:%') AS ja_pagou
            FROM auth_users u WHERE u.organization_slug IS NOT NULL AND u.role='grill_admin' AND u.active=TRUE
            ORDER BY u.organization_slug,u.grill_os_paid_until DESC NULLS LAST`),
        qSafe(grillflow, 'SELECT organization_slug AS slug,MAX(last_seen)::text AS visto_em FROM grill_pdv_devices GROUP BY organization_slug'),
    ]);

    const by = rows => new Map(rows.map(r => [r.slug, r]));
    const salesBy = by(sales), menuBy = by(menu), custBy = by(customers), recBy = by(receivables), ownerBy = by(owners), deviceBy = by(devices);

    const restaurantes = orgs.map(o => {
        const owner = ownerBy.get(o.slug);
        const s = salesBy.get(o.slug);
        const { pagamento, mensalidade } = applyBillingOverrides({
            pagamento: classifyPayment({ jaPagou: !!owner?.ja_pagou, paidUntil: owner?.paid_until }),
            mensalidade: monthlyFeeFor(owner?.grill_os_plan, prices),
        }, o);
        const vendas30d = s?.vendas_30d || 0;
        const receita30d = round2(s?.receita_30d);
        return {
            slug: o.slug,
            nome: o.name,
            appName: o.app_name || null,
            criadoEm: o.created_at,
            plano: owner?.grill_os_plan || null,
            mensalidade,
            suspenso: o.status === 'suspended',
            acessoAte: owner?.paid_until || null,
            pagamento,
            vendas30d,
            receita30d,
            ticketMedio: vendas30d > 0 ? round2(receita30d / vendas30d) : 0,
            ultimaVenda: s?.ultima_venda || null,
            pdvVistoEm: deviceBy.get(o.slug)?.visto_em || null,
            itensCardapioAtivos: menuBy.get(o.slug)?.total || 0,
            clientesAtivos: custBy.get(o.slug)?.total || 0,
            fiadoEmAberto: recBy.get(o.slug) ? { qtd: recBy.get(o.slug).qtd, total: round2(recBy.get(o.slug).total) } : null,
        };
    });

    const pagantes = restaurantes.filter(r => r.pagamento === 'em_dia' && !r.suspenso);
    return {
        resumo: {
            restaurantesTotal: restaurantes.length,
            restaurantesPagantes: pagantes.length,
            emTeste: restaurantes.filter(r => r.pagamento === 'teste').length,
            mrr: round2(pagantes.reduce((sum, r) => sum + r.mensalidade, 0)),
            atrasados: restaurantes.filter(r => r.pagamento === 'atrasado').length,
            expirados: restaurantes.filter(r => r.pagamento === 'expirado').length,
            vendas30d: restaurantes.reduce((sum, r) => sum + r.vendas30d, 0),
            receitaDosClientes30d: round2(restaurantes.reduce((sum, r) => sum + r.receita30d, 0)),
            semVender30d: restaurantes.filter(r => r.vendas30d === 0).length,
        },
        restaurantes,
        observacao: 'MRR = soma da mensalidade dos restaurantes com plano pago em dia (teste e expirados ficam de fora). Valores de plano vêm da Precificação publicada.',
    };
};
