// "Resultado do mês" do GrillFlow: regras puras (sem banco) para poder testar.
import { roundMoney } from './driver_settlement.js';
import { summarizeSalesPeriod } from './sales_period.js';

/**
 * Dias (Brasil) do mês pedido e do anterior. `today` = 'YYYY-MM-DD'. Sem `month`, o mês atual.
 * No mês em andamento, o anterior vai só até o mesmo dia, para comparar períodos do mesmo tamanho.
 */
export function monthDays(month, today) {
  const currentKey = today.slice(0, 7);
  const key = String(month || currentKey);
  if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(key) || key > currentKey) throw new Error('Mês inválido (AAAA-MM)');
  const [y, m] = key.split('-').map(Number);
  const day = (offset, d) => new Date(Date.UTC(y, m - 1 + offset, d)).toISOString().slice(0, 10);
  const lastDay = (offset) => Number(day(offset + 1, 0).slice(8));
  const partial = key === currentKey;
  const previousEnd = partial ? Math.min(Number(today.slice(8)), lastDay(-1)) : lastDay(-1);
  return {
    month: key,
    previousMonth: day(-1, 1).slice(0, 7),
    partial,
    current: { from: day(0, 1), to: partial ? today : day(0, lastDay(0)) },
    previous: { from: day(-1, 1), to: day(-1, previousEnd) },
  };
}

/**
 * sales: linhas de grill_sales (fechadas e canceladas). items: { revenue, covered_revenue } dos itens vendidos;
 * `cmv` = custo pela ficha técnica. O CMV % é só sobre os itens com ficha; sem ficha, `null` (sem dados).
 */
export function summarizeMonth({ sales, items = {}, cmv = 0 }) {
  const { summary } = summarizeSalesPeriod(sales);
  const revenue = Number(items.revenue) || 0;
  const covered = Number(items.covered_revenue) || 0;
  return {
    revenue: summary.total,
    orders: summary.count,
    ticket: summary.count ? roundMoney(summary.total / summary.count) : null,
    cancelledCount: summary.cancelledCount,
    cancelledTotal: summary.cancelledTotal,
    cmvPct: covered > 0 ? (Number(cmv) / covered) * 100 : null,
    cmvCoveragePct: revenue > 0 ? (covered / revenue) * 100 : null,
  };
}
