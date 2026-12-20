// Regras puras do quadro de pedidos do GrillFlow (delivery / balcão / ficha).
// Sem banco aqui: as rotas em routes/grill_pdv_routes.js usam estas funções e os testes cobrem tudo.

import { normalizeChosenOptions } from './menu_options.js';

export const DELIVERY_STATUSES =['preparando', 'pronto', 'saiu', 'entregue', 'cancelado'];
export const DELIVERY_TERMINAL_STATUSES = ['entregue', 'cancelado'];
export const DELIVERY_TYPES = ['delivery', 'balcao', 'ficha'];
export const DELIVERY_SCOPES = ['ativos', 'entregues', 'cancelados'];

const MAX_SEARCH_LENGTH = 80;
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

function clean(value) {
  return typeof value === 'string' ? value.trim().toLowerCase() : '';
}

/** Tipo ausente = delivery (apps antigos não enviam). Valor desconhecido é erro, não fallback silencioso. */
export function normalizeDeliveryType(value) {
  const v = clean(value);
  if (!v) return 'delivery';
  if (!DELIVERY_TYPES.includes(v)) throw new Error(`Tipo de pedido inválido: ${value}`);
  return v;
}

/** Escopo ausente = ativos (é o que o app Flutter já espera de grill:delivery:list). */
export function normalizeDeliveryScope(value) {
  const v = clean(value);
  if (!v) return 'ativos';
  if (!DELIVERY_SCOPES.includes(v)) throw new Error(`Escopo de listagem inválido: ${value}`);
  return v;
}

export function normalizeDeliveryStatus(value) {
  const v = clean(value);
  if (!DELIVERY_STATUSES.includes(v)) throw new Error(`Status de pedido inválido: ${value}`);
  return v;
}

/**
 * Entregue e cancelado são finais (entregue já gerou venda e movimento de caixa).
 * Entre os demais o operador pode avançar, pular etapas (balcão entrega direto) ou voltar uma etapa errada.
 */
export function canTransitionDeliveryStatus(from, to) {
  // `from` vem do banco: valor legado desconhecido conta como não-final, para não travar o pedido.
  const current = clean(from);
  const next = normalizeDeliveryStatus(to);
  if (current === next) return true;
  return !DELIVERY_TERMINAL_STATUSES.includes(current);
}

/** Modalidade gravada em grill_sales ao entregar (alimenta relatórios e fechamento de caixa). */
export function saleModalityFor(orderType) {
  switch (normalizeDeliveryType(orderType)) {
    case 'balcao':
      return 'balcao';
    case 'ficha':
      return 'comanda';
    default:
      return 'delivery';
  }
}

/** Quais statuses entram em cada escopo da listagem. */
export function statusesForScope(scope) {
  switch (normalizeDeliveryScope(scope)) {
    case 'entregues':
      return ['entregue'];
    case 'cancelados':
      return ['cancelado'];
    default:
      return DELIVERY_STATUSES.filter((s) => !DELIVERY_TERMINAL_STATUSES.includes(s));
  }
}

function escapeLike(text) {
  return text.replace(/[\\%_]/g, (m) => `\\${m}`);
}

/**
 * Prepara os parâmetros da busca por número do pedido, cliente, endereço ou telefone.
 * Retorna null quando não há termo. `number` só existe quando o termo é só dígitos (ex.: "1218").
 */
export function buildDeliverySearch(raw) {
  const term = typeof raw === 'string' ? raw.trim().slice(0, MAX_SEARCH_LENGTH) : '';
  if (!term) return null;

  const digits = term.replace(/\D/g, '');
  const onlyDigits = /^\d+$/.test(term);
  return {
    text: `%${escapeLike(term)}%`,
    digits: digits.length >= 3 ? `%${digits}%` : null,
    number: onlyDigits && digits.length <= 9 ? Number(digits) : null,
  };
}

const HISTORY_DEFAULT_LIMIT = 10;
const HISTORY_MAX_LIMIT = 20;

/**
 * Filtro do histórico de pedidos de um cliente. Casa por id do cadastro ou pelos dígitos do telefone
 * (pedidos antigos podem ter sido lançados sem cadastro). Retorna null quando não há como identificar o cliente.
 */
export function buildCustomerHistoryFilter(args) {
  const customerId = typeof args?.customerId === 'string' ? args.customerId.trim().slice(0, 64) : '';
  const digits = typeof args?.phone === 'string' ? args.phone.replace(/\D/g, '') : '';
  if (!customerId && digits.length < 8) return null;
  const n = Math.trunc(Number(args?.limit));
  const limit = Number.isFinite(n) && n > 0 ? Math.min(n, HISTORY_MAX_LIMIT) : HISTORY_DEFAULT_LIMIT;
  return { customerId: customerId || null, digits: digits.length >= 8 ? digits : null, limit };
}

function toMoney(value, label) {
  const n = Number(value ?? 0);
  if (!Number.isFinite(n) || n < 0) throw new Error(`${label} inválido`);
  return Math.round(n * 100) / 100;
}

function normalizeItems(items) {
  if (items == null) return [];
  if (!Array.isArray(items)) throw new Error('Itens do pedido inválidos');
  return items.map((item) => {
    const preco = Number(item?.preco);
    const qtd = Number(item?.qtd ?? 1);
    if (!Number.isFinite(preco) || preco < 0) throw new Error('Preço de item inválido');
    if (!Number.isFinite(qtd) || qtd <= 0) throw new Error('Quantidade de item inválida');
    const normalized = { ...item, preco, qtd };
    if (item?.opcoes !== undefined) normalized.opcoes = normalizeChosenOptions(item.opcoes);
    return normalized;
  });
}

function text(value) {
  const s = typeof value === 'string' ? value.trim() : '';
  return s || null;
}

/**
 * Valida e normaliza o payload de grill:delivery:create.
 * - delivery: exige cliente e endereço;
 * - balcão: cliente opcional ("venda de balcão sem cliente"), sem endereço nem taxa de entrega;
 * - ficha: exige a comanda.
 */
export function normalizeDeliveryCreate(args = {}) {
  const orderType = normalizeDeliveryType(args.orderType);
  const items = normalizeItems(args.items);
  const customerName = text(args.customerName);
  const address = text(args.address);
  const comandaId = text(args.comandaId);

  if (orderType === 'delivery') {
    if (!customerName) throw new Error('Informe o cliente do delivery');
    if (!address) throw new Error('Informe o endereço de entrega');
  }
  if (orderType === 'ficha' && !comandaId) {
    throw new Error('Informe a ficha (comanda) do atendimento');
  }
  if (comandaId && !UUID_RE.test(comandaId)) {
    throw new Error('Ficha (comanda) inválida');
  }

  const deliveryFee = orderType === 'delivery' ? toMoney(args.deliveryFee, 'Taxa de entrega') : 0;
  const subtotal = Math.round(items.reduce((s, i) => s + i.preco * i.qtd, 0) * 100) / 100;
  const surcharge = toMoney(args.surcharge, 'Acréscimo');
  const discount = toMoney(args.discount, 'Desconto');
  const gross = Math.round((subtotal + deliveryFee + surcharge) * 100) / 100;
  if (discount > gross) throw new Error('Desconto maior que o total do pedido');
  const total = Math.round((gross - discount) * 100) / 100;

  // Forma de pagamento escolhida já no lançamento (opcional: apps antigos escolhem na entrega).
  const paymentMethodId = text(args.paymentMethodId);
  const paymentMethodName = text(args.paymentMethodName);
  const paymentType = text(args.paymentType);
  const rawChange = args.changeFor;
  const changeFor = rawChange == null || rawChange === '' ? null : toMoney(rawChange, 'Troco');
  if (changeFor && changeFor < total) throw new Error('O troco deve ser para um valor maior ou igual ao total');

  return {
    orderType,
    customerId: text(args.customerId),
    customerName: customerName ?? (orderType === 'balcao' ? 'Balcão' : null),
    customerPhone: text(args.customerPhone),
    address: orderType === 'delivery' ? address : null,
    comandaId,
    items,
    deliveryFee,
    surcharge,
    discount,
    subtotal,
    total,
    driverName: text(args.driverName),
    notes: text(args.notes),
    deliveryNotes: text(args.deliveryNotes),
    paymentMethodId,
    paymentMethodName,
    paymentType,
    changeFor: changeFor || null,
    salesChannelId: text(args.salesChannelId)?.slice(0, 64) ?? null,
    salesChannelName: text(args.salesChannelName)?.slice(0, MAX_CHANNEL_NAME) ?? null,
    externalOrderNumber: text(args.externalOrderNumber)?.slice(0, 40) ?? null,
  };
}

const MAX_CHANNEL_NAME = 60;

/** Canais de venda criados para toda organização nova (o dono renomeia, remove e cria os dele). */
export const DEFAULT_SALES_CHANNELS = [
  'Via telefone',
  'WhatsApp',
  'Balcão',
  'iFood',
  'Rappi',
  'Uber Eats',
  '99Food',
  'Site',
  'Central de pedidos',
];

/** Nome de canal de venda: 1 a 60 caracteres, espaços colapsados. */
export function normalizeSalesChannelName(raw) {
  const name = typeof raw === 'string' ? raw.replace(/\s+/g, ' ').trim() : '';
  if (!name) throw new Error('Informe o nome do canal de venda');
  if (name.length > MAX_CHANNEL_NAME) throw new Error(`O nome do canal deve ter até ${MAX_CHANNEL_NAME} caracteres`);
  return name;
}

/** Nome de entregador: 1 a 60 caracteres, espaços colapsados. */
export function normalizeDriverName(raw) {
  const name = typeof raw === 'string' ? raw.replace(/\s+/g, ' ').trim() : '';
  if (!name) throw new Error('Informe o nome do entregador');
  if (name.length > 60) throw new Error('O nome do entregador deve ter até 60 caracteres');
  return name;
}

/**
 * Forma de pagamento usada ao entregar: o que veio na chamada tem prioridade; sem nada, vale o que
 * foi escolhido no lançamento do pedido (colunas payment_*). Tudo vazio = o app precisa perguntar.
 */
export function resolveDeliveryPayment(order = {}, args = {}) {
  const fromArgs = {
    paymentMethodId: text(args.paymentMethodId),
    paymentMethodName: text(args.paymentMethodName),
    paymentType: text(args.paymentType),
  };
  if (fromArgs.paymentMethodId || fromArgs.paymentMethodName || fromArgs.paymentType) return fromArgs;
  return {
    paymentMethodId: text(order.payment_method_id),
    paymentMethodName: text(order.payment_method_name),
    paymentType: text(order.payment_type),
  };
}

/** Delivery desligado nas configurações da loja: só o tipo 'delivery' é recusado (balcão e ficha seguem). */
export function assertDeliveryAllowed(orderType, deliveryEnabled) {
  if (orderType === 'delivery' && deliveryEnabled === false) {
    throw new Error('Delivery desativado nas configurações da loja');
  }
}

/** Lista de números de mesa vinda do app: inteiros 1–999 sem repetição (máx. 100). */
export function normalizeTableNumbers(raw) {
  if (!Array.isArray(raw)) return null;
  const out = [];
  for (const v of raw) {
    const n = Number(v);
    if (!Number.isInteger(n) || n < 1 || n > 999 || out.includes(n)) continue;
    out.push(n);
    if (out.length >= 100) break;
  }
  return out.length ? out : null;
}
