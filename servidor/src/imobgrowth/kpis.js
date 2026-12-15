// ImobGrowth — KPIs do negócio (MRR, churn, ativação, trial→pago, funil de prospecção).
// Cálculo puro sobre linhas já lidas do banco; `now` injetado para testar.

const DAY = 86400000;
const day = (v) => (v ? new Date(v).getTime() : null);
const pct = (n, d) => (d > 0 ? Math.round((n / d) * 1000) / 10 : null);

/** Mesmo critério do Triforce › Clientes: ativo, não cancelado, não cortesia. */
export const isPaying = (t) => t.status === 'active' && t.paymentStatus !== 'cancelado' && t.paymentStatus !== 'cortesia';

/**
 * @param {object} i
 * @param {object[]} i.tenants   { status, paymentStatus, monthlyFee, createdAt, canceledAt, trialEndsAt, lastSeenAt, propertyCount, hasPaidInvoice }
 * @param {object[]} i.paidByMonth  [{ month:'YYYY-MM', total }]
 * @param {Record<string, number>} i.funnel  contagem de gt_leads por status (produto imobgrowth)
 */
export function computeKpis({ tenants, paidByMonth = [], funnel = {}, now = new Date() }) {
  const t0 = now.getTime();
  const paying = tenants.filter(isPaying);
  const mrr = paying.reduce((s, t) => s + Number(t.monthlyFee || 0), 0);
  const active = tenants.filter((t) => t.status === 'active' && t.paymentStatus !== 'cancelado');

  const trialing = active.filter((t) => t.trialEndsAt && day(t.trialEndsAt) >= t0 - DAY && !t.hasPaidInvoice);
  const trialEnded = tenants.filter((t) => t.trialEndsAt && day(t.trialEndsAt) < t0 - DAY);
  const trialConverted = trialEnded.filter((t) => t.hasPaidInvoice);

  // Churn dos últimos 30 dias: cancelados na janela ÷ (ativos hoje + cancelados na janela).
  const canceled30 = tenants.filter((t) => t.canceledAt && t0 - day(t.canceledAt) <= 30 * DAY && t0 >= day(t.canceledAt));
  const churn30 = pct(canceled30.length, active.length + canceled30.length);

  const withProps = active.filter((t) => Number(t.propertyCount) > 0);
  const atRisk = active.filter((t) => !t.lastSeenAt || t0 - day(t.lastSeenAt) > 14 * DAY);
  const late = active.filter((t) => t.paymentStatus === 'atrasado');

  const f = (k) => Number(funnel[k] || 0);
  const leadsTotal = Object.values(funnel).reduce((s, n) => s + Number(n || 0), 0);
  const reached = (...keys) => keys.reduce((s, k) => s + f(k), 0);
  const contacted = reached('contatado', 'interessado', 'demo', 'cliente');

  return {
    mrr,
    arpu: paying.length ? mrr / paying.length : 0,
    payingCount: paying.length,
    activeCount: active.length,
    trialingCount: trialing.length,
    lateCount: late.length,
    lateValue: late.reduce((s, t) => s + Number(t.monthlyFee || 0), 0),
    churn30Pct: churn30,
    canceled30Count: canceled30.length,
    activationPct: pct(withProps.length, active.length),
    trialConversionPct: pct(trialConverted.length, trialEnded.length),
    atRiskCount: atRisk.length,
    collected: paidByMonth.map((r) => ({ month: r.month, total: Number(r.total || 0) })),
    funnel: {
      total: leadsTotal,
      novo: f('novo'),
      contatado: f('contatado'),
      interessado: f('interessado'),
      demo: f('demo'),
      cliente: f('cliente'),
      perdido: f('perdido'),
      contactRatePct: pct(contacted, leadsTotal),
      winRatePct: pct(f('cliente'), contacted),
    },
  };
}
