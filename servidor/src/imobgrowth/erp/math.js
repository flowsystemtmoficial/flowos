// ImobGrowth ERP — cálculos puros. Dinheiro sempre em centavos (inteiro); datas 'YYYY-MM-DD'.

export const toCents = (value) => Math.round(Number(value || 0) * 100);
export const fromCents = (cents) => cents / 100;

const pad = (n) => String(n).padStart(2, '0');
const daysIn = (year, month) => new Date(Date.UTC(year, month, 0)).getUTCDate();

/** 'YYYY-MM' somado de [n] meses. */
export function addMonths(competence, n) {
  const [y, m] = competence.split('-').map(Number);
  const total = y * 12 + (m - 1) + n;
  return `${Math.floor(total / 12)}-${pad((total % 12) + 1)}`;
}

/** Dia [day] do mês, encolhido para o último dia quando o mês é mais curto. */
export function dayOfMonth(competence, day) {
  const [y, m] = competence.split('-').map(Number);
  return `${competence}-${pad(Math.min(day, daysIn(y, m)))}`;
}

/**
 * Parcelas de um contrato, com mês comercial de 30 dias. Começando no meio do mês há uma parcela
 * proporcional no início e outra no fim; as duas somam um aluguel.
 * `billingMode`: 'arrears' vence no mês seguinte ao da competência, 'advance' no próprio mês.
 */
export function buildSchedule({ startDate, termMonths, dueDay, billingMode = 'arrears' }) {
  const first = startDate.slice(0, 7);
  const startDay = Math.min(Number(startDate.slice(8, 10)), 30);
  const count = startDay === 1 ? termMonths : termMonths + 1;
  return Array.from({ length: count }, (_, i) => {
    const competence = addMonths(first, i);
    let days = 30;
    if (startDay > 1 && i === 0) days = 31 - startDay;
    if (startDay > 1 && i === count - 1) days = startDay - 1;
    let dueDate = dayOfMonth(billingMode === 'advance' ? competence : addMonths(competence, 1), dueDay);
    if (dueDate < startDate) dueDate = startDate;
    return { competence, dueDate, days };
  });
}

export const prorate = (cents, days) => Math.round((cents * days) / 30);

/** Itens guardam o valor positivo; só o desconto subtrai. */
export const signedCents = (item) => (item.kind === 'discount' ? -1 : 1) * toCents(item.amount);

export const chargeTotal = (items) => items.reduce((sum, i) => sum + signedCents(i), 0);

/**
 * Repasse de uma parcela. A taxa de administração incide sobre aluguel menos desconto;
 * a intermediação que não couber nesta parcela fica para a próxima.
 */
export function computePayout({ items, adminFeePercent, intermediationRemaining = 0, irrf = 0 }) {
  const owner = items.filter((i) => i.destination === 'owner');
  const gross = chargeTotal(owner);
  const base = chargeTotal(owner.filter((i) => i.kind === 'rent' || i.kind === 'discount'));
  const adminFee = Math.max(0, Math.round((base * Number(adminFeePercent || 0)) / 100));
  const available = Math.max(0, gross - adminFee - irrf);
  const intermediation = Math.min(Math.max(0, intermediationRemaining), available);
  return { gross, adminFee, intermediation, irrf, net: gross - adminFee - intermediation - irrf };
}

/** Divide [cents] pelas participações (somam 100) sem perder centavo. */
export function splitByShares(cents, shares) {
  const exact = shares.map((s) => (cents * Number(s)) / 100);
  const out = exact.map(Math.floor);
  let rest = cents - out.reduce((a, b) => a + b, 0);
  const order = exact.map((v, i) => [v - out[i], i]).sort((a, b) => b[0] - a[0] || a[1] - b[1]);
  for (let i = 0; rest > 0; i++, rest--) out[order[i % order.length][1]]++;
  return out;
}

/** Repasse já dividido entre os proprietários, na ordem recebida. */
export function splitPayout(payout, shares) {
  const gross = splitByShares(payout.gross, shares);
  const adminFee = splitByShares(payout.adminFee, shares);
  const intermediation = splitByShares(payout.intermediation, shares);
  const irrf = splitByShares(payout.irrf, shares);
  return shares.map((_, i) => ({
    gross: gross[i],
    adminFee: adminFee[i],
    intermediation: intermediation[i],
    irrf: irrf[i],
    net: gross[i] - adminFee[i] - intermediation[i] - irrf[i],
  }));
}

// ── Cobrança ────────────────────────────────────────────────────────────────

const DAY = 86400000;
const daysBetween = (from, to) => Math.round((Date.parse(`${to}T00:00:00Z`) - Date.parse(`${from}T00:00:00Z`)) / DAY);

/** Multa e juros (pro rata dia, mês de 30) no atraso; desconto de pontualidade até o vencimento. */
export function lateCharges({ total, rent, dueDate, paidOn, finePercent = 0, interestMonthPercent = 0, discountPercent = 0 }) {
  const late = daysBetween(dueDate, paidOn);
  if (late <= 0) return { days: 0, fine: 0, interest: 0, discount: Math.round((rent * Number(discountPercent)) / 100) };
  return {
    days: late,
    fine: Math.round((total * Number(finePercent)) / 100),
    interest: Math.round((total * Number(interestMonthPercent) * late) / 3000),
    discount: 0,
  };
}

/** Acumulado de taxas mensais em %, composto. */
export const accumulate = (rates) => (rates.reduce((f, r) => f * (1 + Number(r) / 100), 1) - 1) * 100;

/** Data somada de [n] meses, encolhendo o dia quando o mês é mais curto. */
export const addMonthsToDate = (date, n) => dayOfMonth(addMonths(date.slice(0, 7), n), Number(date.slice(8, 10)));

/** Próximo aniversário de 12 meses ainda não reajustado. */
export function nextAdjustment(startDate, lastAdjustedOn) {
  let years = 1;
  while (lastAdjustedOn && addMonthsToDate(startDate, years * 12) <= lastAdjustedOn) years++;
  return addMonthsToDate(startDate, years * 12);
}

/** Multa rescisória proporcional ao tempo que faltava. */
export function terminationFine({ rent, fineMonths, startDate, termMonths, endDate }) {
  const scheduledEnd = addMonthsToDate(startDate, termMonths);
  const total = daysBetween(startDate, scheduledEnd);
  const remaining = Math.min(total, Math.max(0, daysBetween(endDate, scheduledEnd)));
  return Math.round((rent * Number(fineMonths) * remaining) / total);
}

// ── Extrato bancário (OFX) ──────────────────────────────────────────────────

/** Lançamentos de um OFX 1.x (SGML, sem fechar as tags) ou 2.x (XML). */
export function parseOfx(content) {
  const out = [];
  for (const block of String(content || '').split(/<STMTTRN>/i).slice(1)) {
    const body = block.split(/<\/STMTTRN>|<\/BANKTRANLIST>/i)[0];
    const tag = (name) => body.match(new RegExp(`<${name}>([^<\\r\\n]*)`, 'i'))?.[1].trim() ?? '';
    const date = tag('DTPOSTED').match(/^(\d{4})(\d{2})(\d{2})/);
    const amount = toCents(tag('TRNAMT').replace(',', '.'));
    const fitid = tag('FITID');
    if (!date || !fitid || !Number.isFinite(amount) || amount === 0) continue;
    out.push({
      fitid: fitid.slice(0, 120),
      postedOn: `${date[1]}-${date[2]}-${date[3]}`,
      amount,
      memo: (tag('MEMO') || tag('NAME')).slice(0, 200),
    });
  }
  return out;
}

/** DRE: soma por conta, só receitas e despesas (dinheiro de terceiros fica de fora). */
export function buildDre(rows) {
  const pick = (kind) => rows.filter((r) => r.kind === kind).map((r) => ({ name: r.name, total: toCents(r.total) }));
  const revenues = pick('revenue');
  const expenses = pick('expense');
  const sum = (list) => list.reduce((s, r) => s + r.total, 0);
  return { revenues, expenses, revenue: sum(revenues), expense: sum(expenses), result: sum(revenues) - sum(expenses) };
}
