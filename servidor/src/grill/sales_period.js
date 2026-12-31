// Relatório "Vendas por período" do GrillFlow: regras puras (sem banco) para poder testar.
import { roundMoney } from './driver_settlement.js';
import { DEFAULT_SHIFTS } from './store_catalogs.js';

export const ORIGINS = ['entrega', 'retirada', 'salao', 'ficha'];
export const TURNS = ['manha', 'almoco', 'jantar'];
// Hora (Brasil) em que cada turno começa. Manhã < 11h, Almoço 11h–16h, Jantar >= 16h.
export const LUNCH_FROM_HOUR = 11;
export const DINNER_FROM_HOUR = 16;

export const NO_SHIFT = 'Fora de turno';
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

const toMinutes = (hhmm) => {
  const [h, m] = String(hhmm ?? '').split(':').map(Number);
  return h * 60 + (m || 0);
};

/**
 * Nome do turno cadastrado que cobre o horário (minutos desde 00:00). O fim não é incluído e um
 * turno que termina antes de começar atravessa a meia-noite. Sem turno: "Fora de turno".
 * shifts: [{ name, startTime, endTime }] na ordem de prioridade.
 */
export function shiftNameAt(shifts, minutes) {
  const hit = (shifts || []).find((t) => {
    const start = toMinutes(t.startTime);
    const end = toMinutes(t.endTime);
    return start < end ? minutes >= start && minutes < end : minutes >= start || minutes < end;
  });
  return hit ? hit.name : NO_SHIFT;
}

const fold = (v) => String(v ?? '').normalize('NFD').replace(/[\u0300-\u036f]/g, '').trim().toLowerCase();

/** Filtro de turno pelo nome, sem diferenciar acento e maiúscula. Vazio = o dia todo. */
export function matchesShift(shiftName, filter) {
  const wanted = fold(filter);
  return !wanted || wanted === 'todos' || fold(shiftName) === wanted;
}

/** Minutos do dia da venda: pelo horário local "AAAA-MM-DDTHH:MM:SS" ou, na falta, pela hora. */
function minutesOfSale(sale) {
  const m = /T(\d{2}):(\d{2})/.exec(String(sale.sold_at || ''));
  return m ? Number(m[1]) * 60 + Number(m[2]) : (Number(sale.hour) || 0) * 60;
}

export function shiftOfSale(shifts, sale) {
  return shiftNameAt(shifts, minutesOfSale(sale));
}

/** Itens gravados em JSON num pedido ({ nome, preco, qtd }). */
function orderItems(value) {
  let list = value;
  if (typeof value === 'string') {
    try { list = JSON.parse(value); } catch { return []; }
  }
  return (Array.isArray(list) ? list : []).map((i) => ({
    productName: String(i?.nome ?? 'Item'),
    quantity: Number(i?.qtd) || 1,
    unitPrice: Number(i?.preco) || 0,
  }));
}

const sumItems = (list) => ({
  items: list.reduce((s, i) => s + i.quantity, 0),
  total: roundMoney(list.reduce((s, i) => s + i.quantity * i.unitPrice, 0)),
});

/**
 * Mesas canceladas antes de receber (não geram venda): os pedidos cancelados juntos viram uma linha.
 * rows: [{ table_id, table_number, cancelled_at, sold_at, hour, consumer, items }]
 */
export function cancelledTableSales(rows) {
  const groups = new Map();
  for (const r of rows || []) {
    const key = `${r.table_id}:${r.cancelled_at}`;
    const g = groups.get(key) ?? {
      id: `mesa:${key}`, modality: 'mesa', table_number: r.table_number, sold_at: r.sold_at, hour: r.hour,
      consumer: r.consumer, status: 'cancelled', item_list: [],
    };
    g.item_list.push(...orderItems(r.items));
    groups.set(key, g);
  }
  return [...groups.values()].map((g) => ({ ...g, ...sumItems(g.item_list) }));
}

/** Pedido de entrega/balcão/ficha cancelado antes de virar venda. `modality` vem de saleModalityFor. */
export function cancelledOrderSale(row, modality) {
  const list = orderItems(row.items);
  return {
    ...row,
    id: `pedido:${row.id}`,
    modality,
    status: 'cancelled',
    service_fee: (Number(row.delivery_fee) || 0) + (Number(row.surcharge) || 0),
    item_list: list,
    items: sumItems(list).items,
  };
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
 *           payment, items, delivery_fee, surcharge, discount, service_fee, total, status, channel, item_list? }]
 * shifts: turnos da loja; item_list só vem nos cancelados sem venda (o app não tem como buscar depois).
 * Entrega e acréscimo vêm do pedido de delivery; a taxa de serviço é o que sobra de service_fee.
 */
export function summarizeSalesPeriod(sales, { couponsIssued = 0, shifts = DEFAULT_SHIFTS } = {}) {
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
      shift: shiftOfSale(shifts, s),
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
      ...(s.item_list ? { itemList: s.item_list } : {}),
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
