// Acerto de garçons do GrillFlow: repasse da taxa de serviço das vendas de mesa de cada garçom.
import { roundMoney } from './driver_settlement.js';

/** Garçom da venda: coluna waiter_name; vendas antigas guardavam "Garçom: Nome" nas observações. */
export function waiterOfSale(sale) {
  const own = typeof sale?.waiter_name === 'string' ? sale.waiter_name.trim() : '';
  if (own) return own;
  const m = /^Garçom:\s*(.+)$/m.exec(String(sale?.notes ?? ''));
  return m ? m[1].trim() : '';
}

/** Linha do acerto de um garçom. Pago = vendas já ligadas a um acerto. */
export function summarizeWaiter(waiter, sales) {
  let total = 0;
  let paid = 0;
  for (const s of sales) {
    const fee = roundMoney(s.service_fee ?? 0);
    total += fee;
    if (s.waiter_settlement_id) paid += fee;
  }
  const t = roundMoney(total);
  const p = roundMoney(paid);
  const balance = roundMoney(t - p);
  return {
    waiter,
    salesCount: sales.length,
    total: t,
    paid: p,
    balance,
    status: balance > 0 ? 'pendente' : (t > 0 ? 'pago' : 'vazio'),
  };
}
