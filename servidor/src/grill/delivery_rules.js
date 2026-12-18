// Regras puras do quadro de pedidos do GrillFlow (delivery / balcão / ficha).
// Sem banco aqui: as rotas em routes/grill_pdv_routes.js usam estas funções e os testes cobrem tudo.

export const DELIVERY_STATUSES = ['preparando', 'pronto', 'saiu', 'entregue', 'cancelado'];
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
    return { ...item, preco, qtd };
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

  return {
    orderType,
    customerId: text(args.customerId),
    customerName: customerName ?? (orderType === 'balcao' ? 'Balcão' : null),
    customerPhone: text(args.customerPhone),
    address: orderType === 'delivery' ? address : null,
    comandaId,
    items,
    deliveryFee,
    subtotal,
    total: Math.round((subtotal + deliveryFee) * 100) / 100,
    driverName: text(args.driverName),
    notes: text(args.notes),
  };
}
