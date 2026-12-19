// Relatório "Vendas por período" do GrillFlow: regras puras (sem banco) para poder testar.
import { roundMoney } from './driver_settlement.js';

export const ORIGINS = ['entrega', 'retirada', 'salao', 'ficha'];
export const TURNS = ['manha', 'almoco', 'jantar'];
// Hora (Brasil) em que cada turno começa. Manhã < 11h, Almoço 11h–16h, Jantar >= 16h.
export const LUNCH_FROM_HOUR = 11;
export const DINNER_FROM_HOUR = 16;

const TURN_LABEL = { manha: 'Manhã', almoco: 'Almoço', jantar: 'Jantar' };
const ORIGIN_LABEL = { entrega: 'Entrega', retirada: 'Balcão', salao: 'Mesa', ficha: 'Ficha' };

/** Turno pela hora local (0–23). */
export function turnOfHour(hour) {
  const h = Number(hour);
  if (!Number.isFinite(h) || h < LUNCH_FROM_HOUR) return 'manha';
  return h < DINNER_FROM_HOUR ? 'almoco' : 'jantar';
}

/** Origem (Entrega / Retirada / Salão / Ficha) pela modalidade da venda e pelo tipo do pedido de origem. */
export function originOf(sale) {
  const modality = String(sale.modality || '').toLowerCase();
  const orderType = String(sale.order_type || '').toLowerCase();
  if (modality === 'delivery') return 'entrega';
  if (modality === 'balcao') return 'retirada';
  if (orderType === 'ficha') return 'ficha';
  return 'salao';
}

/** Lista de origens vinda do app ("entrega,salao" ou array). Vazio = todas. Valor desconhecido é erro. */
export function normalizeOrigins(value) {
  const list = Array.isArray(value) ? value : String(value ?? '').split(',');
  const out = [...new Set(list.map((v) => String(v).trim().toLowerCase()).filter(Boolean))];
  for (const o of out) if (!ORIGINS.includes(o)) throw new Error(`Origem inválida: ${o}`);
  return out;
}

/** Turno do filtro: vazio = o dia todo. */
export function normalizeTurn(value) {
  const v = String(value ?? '').trim().toLowerCase();
  if (!v || v === 'todos') return '';
  if (!TURNS.includes(v)) throw new Error(`Turno inválido: ${value}`);
  return v;
}

/** Número exibido do pedido: "1213", "Ficha 1", "Mesa: 18", "Comanda 4". */
export function orderNumberOf(sale) {
  const origin = originOf(sale);
  if (origin === 'salao' && sale.table_number != null) return `Mesa: ${sale.table_number}`;
  if (origin === 'salao' && sale.comanda_number != null) return `Comanda ${sale.comanda_number}`;
  if (sale.order_number != null) return origin === 'ficha' ? `Ficha ${sale.order_number}` : String(sale.order_number);
  if (sale.comanda_number != null) return `Comanda ${sale.comanda_number}`;
  return String(sale.id || '').slice(0, 8);
}

/**
 * Monta a lista de pedidos e o resumo.
 * sales: [{ id, modality, order_type, table_number, comanda_number, order_number, sold_at, hour, consumer,
 *           payment, items, delivery_fee, surcharge, discount, service_fee, total, status, channel }]
 * Entrega e acréscimo vêm do pedido de delivery; a taxa de serviço é o que sobra de service_fee.
 */
export function summarizeSalesPeriod(sales, { couponsIssued = 0 } = {}) {
  const orders = [];
  const byOrigin = {};
  for (const o of ORIGINS) byOrigin[o] = { count: 0, total: 0 };
  const channels = new Map();
  let cancelled = 0;
  let cancelledTotal = 0;
  let closedCount = 0;
  let total = 0;
  let items = 0;
  let delivery = 0;
  let service = 0;
  let surcharge = 0;
  let discount = 0;
  let tableOrders = 0;

  for (const s of sales || []) {
    const origin = originOf(s);
    const deliveryFee = origin === 'entrega' ? Number(s.delivery_fee) || 0 : 0;
    const extra = origin === 'entrega' ? Number(s.surcharge) || 0 : 0;
    const serviceFee = Math.max(0, (Number(s.service_fee) || 0) - deliveryFee - extra);
    const sale = {
      id: String(s.id),
      number: orderNumberOf(s),
      soldAt: s.sold_at || null,
      consumer: String(s.consumer || '').trim() || 'Consumidor não identificado',
      payment: String(s.payment || '').trim(),
      shift: TURN_LABEL[turnOfHour(s.hour)],
      origin,
      originLabel: ORIGIN_LABEL[origin],
      channel: String(s.channel || '').trim(),
      status: s.status === 'cancelled' ? 'cancelled' : 'closed',
      items: Number(s.items) || 0,
      delivery: roundMoney(deliveryFee),
      surcharge: roundMoney(extra),
      discount: roundMoney(Number(s.discount) || 0),
      service: roundMoney(serviceFee),
      total: roundMoney(Number(s.total) || 0),
    };
    orders.push(sale);

    if (sale.status === 'cancelled') {
      cancelled += 1;
      cancelledTotal += sale.total;
      continue;
    }
    closedCount += 1;
    total += sale.total;
    items += sale.items;
    delivery += sale.delivery;
    service += sale.service;
    surcharge += sale.surcharge;
    discount += sale.discount;
    byOrigin[origin].count += 1;
    byOrigin[origin].total += sale.total;
    if (origin === 'salao') tableOrders += 1;
    if (sale.channel) {
      const c = channels.get(sale.channel) || { channel: sale.channel, count: 0, total: 0 };
      c.count += 1;
      c.total += sale.total;
      channels.set(sale.channel, c);
    }
  }

  const ticket = (o) => (byOrigin[o].count ? roundMoney(byOrigin[o].total / byOrigin[o].count) : 0);
  return {
    orders,
    summary: {
      count: closedCount,
      cancelledCount: cancelled,
      total: roundMoney(total),
      cancelledTotal: roundMoney(cancelledTotal),
      items,
      deliveryFees: roundMoney(delivery),
      serviceFees: roundMoney(service),
      surcharges: roundMoney(surcharge),
      discounts: roundMoney(discount),
      ticketDelivery: ticket('entrega'),
      ticketCounter: ticket('retirada'),
      ticketTable: ticket('salao'),
      ticketFicha: ticket('ficha'),
      countDelivery: byOrigin.entrega.count,
      countCounter: byOrigin.retirada.count,
      countFicha: byOrigin.ficha.count,
      countTable: byOrigin.salao.count,
      tableOrders,
      couponsIssued: Number(couponsIssued) || 0,
      channels: [...channels.values()]
        .map((c) => ({ channel: c.channel, count: c.count, total: roundMoney(c.total) }))
        .sort((a, b) => b.total - a.total || a.channel.localeCompare(b.channel, 'pt-BR')),
    },
  };
}
