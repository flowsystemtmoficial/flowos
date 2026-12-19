// Acerto de entregadores do GrillFlow: comissão por entrega + diária por dia trabalhado.

const DAY_RE = /^\d{4}-\d{2}-\d{2}$/;
const MAX_RANGE_DAYS = 93;
const MAX_MONEY = 100000;

export function roundMoney(value) {
  return Math.round((Number(value) + Number.EPSILON) * 100) / 100;
}

/** Valor em reais >= 0 (comissão, diária). */
export function normalizeMoney(value, label) {
  const n = Number(value);
  if (value === '' || value === null || value === undefined || !Number.isFinite(n) || n < 0 || n > MAX_MONEY) {
    throw new Error(`${label} inválido`);
  }
  return roundMoney(n);
}

export function normalizeDay(value, label = 'Data') {
  const s = String(value ?? '').trim();
  const d = new Date(`${s}T00:00:00Z`);
  if (!DAY_RE.test(s) || Number.isNaN(d.getTime()) || d.toISOString().slice(0, 10) !== s) {
    throw new Error(`${label} inválida`);
  }
  return s;
}

/** Período inclusivo "YYYY-MM-DD". */
export function normalizeRange(from, to) {
  const f = normalizeDay(from, 'Data inicial');
  const t = normalizeDay(to, 'Data final');
  if (f > t) throw new Error('A data final é anterior à inicial');
  const days = (Date.parse(`${t}T00:00:00Z`) - Date.parse(`${f}T00:00:00Z`)) / 86400000 + 1;
  if (days > MAX_RANGE_DAYS) throw new Error(`O período pode ter no máximo ${MAX_RANGE_DAYS} dias`);
  return { from: f, to: t };
}

/** Bairro a partir do endereço "Rua, nº - Complemento - Bairro - Cidade" (melhor esforço). */
export function neighborhoodOf(address) {
  const parts = String(address ?? '').split(' - ').map((p) => p.trim()).filter(Boolean);
  if (parts.length >= 3) return parts[parts.length - 2];
  if (parts.length === 2) return parts[1];
  return '';
}

/** Comissão do pedido: a lançada no pedido; senão a padrão do entregador; senão 0. */
export function effectiveCommission(order, driver) {
  const own = order?.driver_commission;
  if (own !== null && own !== undefined) return roundMoney(own);
  return roundMoney(driver?.default_commission ?? 0);
}

/** Linha do acerto de um entregador. Pago = itens já ligados a um acerto. */
export function summarizeDriver(driver, orders, dailies) {
  let deliveriesTotal = 0;
  let paid = 0;
  for (const o of orders) {
    const c = effectiveCommission(o, driver);
    deliveriesTotal += c;
    if (o.driver_settlement_id) paid += c;
  }
  let dailiesTotal = 0;
  for (const d of dailies) {
    const a = roundMoney(d.amount);
    dailiesTotal += a;
    if (d.settlement_id) paid += a;
  }
  const total = roundMoney(deliveriesTotal + dailiesTotal);
  const paidTotal = roundMoney(paid);
  const balance = roundMoney(total - paidTotal);
  return {
    driver: driver.name,
    deliveriesCount: orders.length,
    deliveriesTotal: roundMoney(deliveriesTotal),
    dailiesCount: dailies.length,
    dailiesTotal: roundMoney(dailiesTotal),
    total,
    paid: paidTotal,
    balance,
    status: balance > 0 ? 'pendente' : (total > 0 ? 'pago' : 'vazio'),
  };
}

export function matchesStatusFilter(row, status) {
  const s = String(status ?? '').toLowerCase();
  if (!s || s === 'todos') return true;
  if (s === 'pendente') return row.status === 'pendente';
  if (s === 'pago') return row.status === 'pago';
  throw new Error('Status inválido');
}
