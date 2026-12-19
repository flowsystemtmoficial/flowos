// Regras puras dos relatórios do GrillFlow (sem acesso a banco, para poder testar).
import { neighborhoodOf, roundMoney } from './driver_settlement.js';

const NO_AREA = 'Sem área cadastrada';
const PICKUP_AREA = 'Delivery - Retirada';

/** Minúsculas e sem acento, para comparar bairro com o nome da área. */
export function foldText(value) {
  return String(value ?? '').normalize('NFD').replace(/[\u0300-\u036f]/g, '').trim().toLowerCase();
}

/**
 * Agrupa pedidos de delivery por área de entrega. O pedido não guarda a área: ela é achada pelo bairro do
 * endereço ("Rua, nº - Complemento - Bairro - Cidade"). Sem bairro conhecido, o pedido cai em "Sem área cadastrada".
 * Pedidos de retirada (order_type 'balcao') não têm endereço: caem todos em "Delivery - Retirada".
 * orders: [{ address, order_type?, delivery_fee, subtotal, total }]; areas: [{ name }].
 */
export function groupDeliveryByArea(orders, areas) {
  const names = new Map((areas || []).map((a) => [foldText(a.name), a.name]));
  const groups = new Map();
  for (const o of orders || []) {
    const pickup = String(o.order_type || '').toLowerCase() === 'balcao';
    const area = pickup ? PICKUP_AREA : names.get(foldText(neighborhoodOf(o.address))) || NO_AREA;
    const g = groups.get(area) || { area, orders: 0, subtotal: 0, deliveryFees: 0, total: 0 };
    g.orders += 1;
    g.subtotal += Number(o.subtotal) || 0;
    g.deliveryFees += Number(o.delivery_fee) || 0;
    g.total += Number(o.total) || 0;
    groups.set(area, g);
  }
  const grand = [...groups.values()].reduce((sum, g) => sum + g.total, 0);
  return [...groups.values()]
    .map((g) => ({
      area: g.area,
      orders: g.orders,
      subtotal: roundMoney(g.subtotal),
      deliveryFees: roundMoney(g.deliveryFees),
      total: roundMoney(g.total),
      avgTicket: g.orders ? roundMoney(g.total / g.orders) : 0,
      percent: grand > 0 ? Math.round((g.total / grand) * 10000) / 100 : 0,
    }))
    .sort((a, b) => b.total - a.total || a.area.localeCompare(b.area, 'pt-BR'));
}

/** Filtro de status da venda do relatório de cupons: 'valid' (padrão), 'cancelled' ou 'all'. */
export function normalizeCouponSales(value) {
  const v = String(value ?? '').trim().toLowerCase();
  return v === 'cancelled' || v === 'all' ? v : 'valid';
}

/** Trecho de SQL (sobre grill_delivery_orders.status) para o filtro acima; valores fixos, sem entrada do usuário. */
export function couponSalesStatusSql(value) {
  const mode = normalizeCouponSales(value);
  if (mode === 'cancelled') return "AND status = 'cancelado'";
  if (mode === 'all') return '';
  return "AND status <> 'cancelado'";
}

/** Junta os cupons cadastrados com o uso no período (por código). */
export function mergeCouponUsage(coupons, usage) {
  const byCode = new Map((usage || []).map((u) => [String(u.code).toUpperCase(), u]));
  return (coupons || []).map((c) => {
    const u = byCode.get(String(c.code).toUpperCase());
    return {
      code: c.code,
      type: c.type,
      value: Number(c.value) || 0,
      active: !!c.active,
      usedCount: Number(c.used_count) || 0,
      maxUses: c.max_uses == null ? null : Number(c.max_uses),
      validFrom: c.valid_from || null,
      validUntil: c.valid_until || null,
      periodUses: u ? Number(u.uses) || 0 : 0,
      periodDiscount: u ? roundMoney(u.discount) : 0,
    };
  });
}
