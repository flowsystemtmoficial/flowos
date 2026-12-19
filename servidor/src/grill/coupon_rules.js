// Cupons de desconto do GrillFlow (código digitado no pedido).
//
// Tipos: 'percent' (value = % sobre o subtotal dos itens, 0 < value <= 100) e
//        'fixed'   (value = valor em reais, limitado ao subtotal).
// Datas são 'YYYY-MM-DD' (dia inteiro, horário de Brasília) e o limite de usos conta pedidos criados.

const CODE_RE = /^[A-Z0-9_-]{3,30}$/;
const DATE_RE = /^\d{4}-\d{2}-\d{2}$/;

export const COUPON_TYPES = ['percent', 'fixed'];

function round2(n) {
  return Math.round(n * 100) / 100;
}

/** Código sempre em maiúsculas e sem espaços nas pontas. */
export function normalizeCouponCode(raw) {
  const code = typeof raw === 'string' ? raw.trim().toUpperCase() : '';
  if (!CODE_RE.test(code)) throw new Error('Código do cupom inválido (3 a 30 letras, números, - ou _)');
  return code;
}

function optionalDate(raw, label) {
  if (raw == null || raw === '') return null;
  if (typeof raw !== 'string' || !DATE_RE.test(raw) || Number.isNaN(Date.parse(`${raw}T00:00:00Z`))) {
    throw new Error(`${label} inválida`);
  }
  return raw;
}

/** Valida os campos de um cupom recebidos do app. */
export function normalizeCoupon(args = {}) {
  const code = normalizeCouponCode(args.code);
  const type = args.type;
  if (!COUPON_TYPES.includes(type)) throw new Error('Tipo de cupom inválido');

  const value = Number(args.value);
  if (!Number.isFinite(value) || value <= 0) throw new Error('Valor do desconto inválido');
  if (type === 'percent' && value > 100) throw new Error('O desconto percentual não pode passar de 100%');

  const minOrder = args.minOrder == null || args.minOrder === '' ? 0 : Number(args.minOrder);
  if (!Number.isFinite(minOrder) || minOrder < 0) throw new Error('Pedido mínimo inválido');

  const validFrom = optionalDate(args.validFrom, 'Data inicial');
  const validUntil = optionalDate(args.validUntil, 'Data final');
  if (validFrom && validUntil && validFrom > validUntil) throw new Error('A data final é anterior à inicial');

  let maxUses = null;
  if (args.maxUses != null && args.maxUses !== '') {
    maxUses = Number(args.maxUses);
    if (!Number.isInteger(maxUses) || maxUses < 1) throw new Error('Limite de usos inválido');
  }

  return {
    code,
    type,
    value: round2(value),
    minOrder: round2(minOrder),
    validFrom,
    validUntil,
    maxUses,
    active: args.active !== false,
  };
}

/** Data de hoje (YYYY-MM-DD) no horário de Brasília (UTC-3, sem horário de verão). */
export function brazilToday(now = new Date()) {
  return new Date(now.getTime() - 3 * 3600 * 1000).toISOString().slice(0, 10);
}

/**
 * Confere se o cupom vale para o subtotal e devolve o desconto em reais.
 * `coupon` usa os nomes do banco: type, value, min_order, valid_from, valid_until, max_uses, used_count, active.
 * Lança Error com mensagem pronta para o operador quando não vale.
 */
export function couponDiscount(coupon, subtotal, now = new Date()) {
  if (!coupon || coupon.active === false) throw new Error('Cupom inválido ou inativo');
  const today = brazilToday(now);
  if (coupon.valid_from && today < coupon.valid_from) throw new Error('Este cupom ainda não está valendo');
  if (coupon.valid_until && today > coupon.valid_until) throw new Error('Este cupom expirou');
  if (coupon.max_uses != null && Number(coupon.used_count ?? 0) >= Number(coupon.max_uses)) {
    throw new Error('Este cupom já atingiu o limite de usos');
  }
  const minOrder = Number(coupon.min_order ?? 0);
  if (subtotal < minOrder) throw new Error(`Pedido mínimo para este cupom: R$ ${minOrder.toFixed(2).replace('.', ',')}`);

  const value = Number(coupon.value);
  const amount = coupon.type === 'percent' ? round2((subtotal * value) / 100) : Math.min(round2(value), subtotal);
  return Math.max(0, amount);
}

/**
 * Soma o desconto do cupom ao pedido já normalizado, sem deixar o total negativo.
 * Devolve uma cópia com `discount`, `total` e `couponCode`.
 */
export function applyCouponToOrder(order, code, amount) {
  const gross = round2(order.subtotal + order.deliveryFee + order.surcharge);
  const applied = Math.min(amount, Math.max(0, round2(gross - order.discount)));
  const discount = round2(order.discount + applied);
  return { ...order, discount, total: round2(gross - discount), couponCode: code };
}
