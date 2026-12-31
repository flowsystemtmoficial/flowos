// Fluxo de caixa mensal do GrillFlow: regras puras (sem banco) para poder testar.
// A rota agrega no SQL por mês ("YYYY-MM") e esta função monta a matriz de 12 meses.
import { roundMoney } from './driver_settlement.js';

export const ACCOUNTS = ['todas', 'caixa', 'banco'];

/** Conta do filtro: vazio = todas. Valor desconhecido é erro. */
export function normalizeAccount(value) {
  const v = String(value ?? '').trim().toLowerCase();
  if (!v) return 'todas';
  if (!ACCOUNTS.includes(v)) throw new Error(`Conta inválida: ${value}`);
  return v;
}

/** Ano do filtro (2000–2100); vazio = ano informado em `fallback`. */
export function normalizeYear(value, fallback) {
  if (value === undefined || value === null || value === '') return fallback;
  const y = Number(value);
  if (!Number.isInteger(y) || y < 2000 || y > 2100) throw new Error('Ano inválido');
  return y;
}

/** Venda em dinheiro entra no Caixa; Pix, cartão e demais formas entram no Banco. */
export function accountOfPayment(type) {
  return String(type || '').toLowerCase() === 'cash' ? 'caixa' : 'banco';
}

const num = (v) => Number(v) || 0;
const monthsOf = (year) => Array.from({ length: 12 }, (_, i) => `${year}-${String(i + 1).padStart(2, '0')}`);

/**
 * Monta a matriz do ano.
 * Entradas (cada linha com `ym` = "YYYY-MM", `amount`; só até dezembro do ano pedido):
 *  sales:        { ym, name, type, amount }            recebimentos por forma de pagamento (fiado fora)
 *  credit:       { ym, amount }                        fiado recebido (entra no Caixa)
 *  income:       { ym, category, amount }              receitas avulsas (Caixa)
 *  expenses:     { ym, category, amount }              despesas avulsas (Caixa)
 *  payablesPaid: { ym, name, type, amount }            pagamentos de contas; type 'banco' vai pro Banco, o resto pro Caixa
 *  settlements:  { ym, name, amount }                  acerto de entregadores e garçons (Caixa)
 *  payablesDue:  { ym, name, amount }                  saldo a pagar por vencimento (só com includeForecast)
 */
export function buildCashFlow({
  year, account = 'todas', includeForecast = false,
  sales = [], credit = [], income = [], expenses = [], payablesPaid = [], settlements = [], payablesDue = [],
} = {}) {
  const months = monthsOf(year);
  const first = months[0];
  const wantCaixa = account !== 'banco';
  const wantBanco = account !== 'caixa';

  // opening acumula o que aconteceu antes do ano; values[i] o que aconteceu em cada mês.
  const makeLine = () => ({ opening: 0, values: new Array(12).fill(0) });
  const add = (line, ym, amount) => {
    if (ym < first) line.opening += amount;
    else {
      const i = months.indexOf(ym);
      if (i >= 0) line.values[i] += amount;
    }
  };

  const groups = new Map(); // chave -> { label, section, line }
  const order = [];
  const put = (section, label, ym, amount, parent) => {
    const key = `${section}|${parent || ''}|${label}`;
    let g = groups.get(key);
    if (!g) {
      g = { key, section, label, parent: parent || null, line: makeLine() };
      groups.set(key, g);
      order.push(g);
    }
    add(g.line, ym, num(amount));
  };

  if (wantBanco || wantCaixa) {
    for (const s of sales) {
      const acc = accountOfPayment(s.type);
      if ((acc === 'caixa' && !wantCaixa) || (acc === 'banco' && !wantBanco)) continue;
      put('receitas', s.name || 'Sem forma de pagamento', s.ym, s.amount);
    }
  }
  if (wantCaixa) {
    for (const r of credit) put('receitas', 'Fiado recebido', r.ym, r.amount);
    for (const r of income) put('receitas', r.category || 'Receitas avulsas', r.ym, r.amount);
    for (const r of expenses) put('despesas', r.category || 'Sem categoria', r.ym, r.amount);
    for (const r of settlements) put('despesas', r.name || 'Acertos', r.ym, r.amount, 'Acertos de entregadores e garçons');
  }
  for (const r of payablesPaid) {
    if (r.type === 'banco' ? !wantBanco : !wantCaixa) continue;
    put('despesas', r.name || 'Sem fornecedor', r.ym, r.amount, 'Contas a pagar');
  }
  const forecast = makeLine();
  if (includeForecast && wantCaixa) for (const r of payablesDue) add(forecast, r.ym, num(r.amount));

  const lines = order.filter((g) => g.line.opening !== 0 || g.line.values.some((v) => v !== 0));
  // Pais agrupados (Contas a pagar, Acertos): somam os filhos.
  const parents = new Map();
  for (const g of lines) {
    if (!g.parent) continue;
    const pk = `${g.section}|${g.parent}`;
    const p = parents.get(pk) ?? { key: `${pk}|`, section: g.section, label: g.parent, parent: null, isParent: true, line: makeLine() };
    p.line.opening += g.line.opening;
    g.line.values.forEach((v, i) => { p.line.values[i] += v; });
    parents.set(pk, p);
  }
  const top = [...lines.filter((g) => !g.parent), ...parents.values()];
  const totalOf = (section) => {
    const t = makeLine();
    for (const g of top) {
      if (g.section !== section) continue;
      t.opening += g.line.opening;
      g.line.values.forEach((v, i) => { t.values[i] += v; });
    }
    return t;
  };
  const rec = totalOf('receitas');
  const desp = totalOf('despesas');

  // Saldo: abertura do ano = líquido de antes do ano; cada mês parte do saldo final do anterior.
  const openingYear = rec.opening - desp.opening - (includeForecast ? forecast.opening : 0);
  const opening = [];
  const result = [];
  const closing = [];
  let run = openingYear;
  for (let i = 0; i < 12; i += 1) {
    opening.push(run);
    const net = rec.values[i] - desp.values[i] - (includeForecast ? forecast.values[i] : 0);
    result.push(net);
    run += net;
    closing.push(run);
  }

  const r2 = (arr) => arr.map(roundMoney);
  const row = (key, label, section, kind, values, extra = {}) => ({
    key, label, section, kind, values: r2(values), total: roundMoney(values.reduce((a, b) => a + b, 0)), ...extra,
  });
  const byLabel = (a, b) => a.label.localeCompare(b.label, 'pt-BR');
  const body = (section) => {
    const out = [];
    for (const g of top.filter((t) => t.section === section).sort(byLabel)) {
      out.push(row(g.key, g.label, section, 'item', g.line.values, { group: !!g.isParent }));
      if (g.isParent) {
        for (const c of lines.filter((l) => l.section === section && l.parent === g.label).sort(byLabel)) {
          out.push(row(c.key, c.label, section, 'item', c.line.values, { parent: g.key }));
        }
      }
    }
    return out;
  };

  const rows = [
    row('opening', 'Saldo anterior', 'saldo', 'opening', opening, { total: roundMoney(openingYear) }),
    ...body('receitas'),
    row('receitas-total', 'Total', 'receitas', 'total', rec.values),
    ...body('despesas'),
  ];
  if (includeForecast) rows.push(row('forecast', 'Previsto (a pagar)', 'despesas', 'forecast', forecast.values));
  rows.push(
    row('despesas-total', 'Total', 'despesas', 'total', desp.values.map((v, i) => v + (includeForecast ? forecast.values[i] : 0))),
    row('result', 'Resultado do mês', 'resultado', 'result', result),
    row('closing', 'Saldo final', 'resultado', 'closing', closing, { total: roundMoney(closing[11]) }),
  );

  return { year, account, includeForecast: !!includeForecast, months, rows };
}
