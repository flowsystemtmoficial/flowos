// DRE mensal do GrillFlow: regras puras (sem banco) para poder testar.
// A rota agrega no SQL por mês ("YYYY-MM") e esta função monta o quadro (regime de competência).
import { roundMoney } from './driver_settlement.js';

/** Grupo do DRE que a categoria financeira pode ter. Vazio = padrão (despesa → administrativas, receita → operacional). */
export const DRE_GROUPS = [
  'operacional', 'impostos', 'custo_vendas', 'administrativas', 'financeiras',
  'nao_operacional', 'ir', 'pro_labore', 'ignorar',
];

/** Grupo informado pelo app: vazio = null; valor desconhecido é erro. */
export function normalizeDreGroup(value) {
  const v = String(value ?? '').trim().toLowerCase();
  if (!v) return null;
  if (!DRE_GROUPS.includes(v)) throw new Error(`Grupo de DRE inválido: ${value}`);
  return v;
}

/** Quantidade de meses da janela (1–12); vazio = 3. */
export function normalizeMonthsCount(value) {
  if (value === undefined || value === null || value === '') return 3;
  const n = Number(value);
  if (!Number.isInteger(n) || n < 1 || n > 12) throw new Error('Quantidade de meses inválida (1 a 12)');
  return n;
}

/** Mês inicial "YYYY-MM"; vazio = `fallback`. */
export function normalizeStartMonth(value, fallback) {
  const v = String(value ?? '').trim();
  if (!v) return fallback;
  const m = /^(\d{4})-(\d{2})$/.exec(v);
  if (!m || Number(m[1]) < 2000 || Number(m[1]) > 2100 || Number(m[2]) < 1 || Number(m[2]) > 12) {
    throw new Error('Mês inicial inválido (AAAA-MM)');
  }
  return v;
}

/** Lista "YYYY-MM" de `count` meses a partir de `start`. */
export function monthsFrom(start, count) {
  let y = Number(start.slice(0, 4));
  let m = Number(start.slice(5, 7));
  const out = [];
  for (let i = 0; i < count; i += 1) {
    out.push(`${y}-${String(m).padStart(2, '0')}`);
    m += 1;
    if (m > 12) { m = 1; y += 1; }
  }
  return out;
}

const num = (v) => Number(v) || 0;
const byLabel = (a, b) => a.label.localeCompare(b.label, 'pt-BR');

/**
 * Monta o quadro do período.
 * Entradas (cada linha com `ym` = "YYYY-MM" e `amount`; meses fora da janela são ignorados):
 *  sales:       { ym, amount }                  vendas fechadas (fiado incluso)
 *  cmv:         { ym, name, amount }            custo dos ingredientes vendidos (ficha técnica), name = grupo do ingrediente
 *  ledger:      { ym, type: income|expense, category, amount }   lançamentos avulsos
 *  payables:    { ym, category, name, amount }  contas a pagar pelo vencimento (valor cheio)
 *  settlements: { ym, name, amount }            acerto de entregadores e garçons
 *  groups:      { [nomeDaCategoriaEmMinúsculas]: grupoDre }
 */
export function buildDre({
  months, sales = [], cmv = [], ledger = [], payables = [], settlements = [], groups = {},
} = {}) {
  const idx = new Map(months.map((m, i) => [m, i]));
  const n = months.length;
  const zeros = () => new Array(n).fill(0);

  // bucket[grupo] = Map(rótulo -> valores)
  const buckets = new Map([...DRE_GROUPS, 'cmv'].map((g) => [g, new Map()]));
  const put = (group, label, ym, amount) => {
    const i = idx.get(ym);
    if (i === undefined) return;
    const map = buckets.get(group);
    if (!map.has(label)) map.set(label, zeros());
    map.get(label)[i] += num(amount);
  };

  const groupOf = (category, kind) => {
    const g = groups[String(category ?? '').trim().toLowerCase()] || null;
    if (g === 'ignorar') return null;
    if (kind === 'income') return g === 'nao_operacional' ? 'nao_operacional' : 'operacional';
    return g && !['operacional', 'nao_operacional'].includes(g) ? g : 'administrativas';
  };

  for (const s of sales) put('operacional', 'Vendas', s.ym, s.amount);
  for (const c of cmv) put('cmv', c.name || 'Sem grupo', c.ym, c.amount);
  for (const r of ledger) {
    const kind = r.type === 'income' ? 'income' : 'expense';
    const g = groupOf(r.category, kind);
    if (g) put(g, r.category || (kind === 'income' ? 'Receitas avulsas' : 'Sem categoria'), r.ym, r.amount);
  }
  for (const r of payables) {
    const g = groupOf(r.category, 'expense');
    if (g) put(g, r.name || r.category || 'Contas a pagar', r.ym, r.amount);
  }
  for (const r of settlements) put('custo_vendas', r.name || 'Acertos', r.ym, r.amount);

  const sum = (map) => {
    const t = zeros();
    for (const v of map.values()) v.forEach((x, i) => { t[i] += x; });
    return t;
  };
  const total = (g) => sum(buckets.get(g));
  const sub = (a, ...rest) => a.map((v, i) => v - rest.reduce((s, r) => s + r[i], 0));

  const bruta = total('operacional');
  const impostos = total('impostos');
  const liquida = sub(bruta, impostos);
  const cmvT = total('cmv');
  const custoVendas = total('custo_vendas');
  const lucroBruto = sub(liquida, cmvT, custoVendas);
  const adm = total('administrativas');
  const fin = total('financeiras');
  const lucroOp = sub(lucroBruto, adm, fin);
  const naoOp = total('nao_operacional');
  const lair = lucroOp.map((v, i) => v + naoOp[i]);
  const ir = total('ir');
  const lucroPreProLabore = sub(lair, ir);
  const proLabore = total('pro_labore');
  const lucroLiquido = sub(lucroPreProLabore, proLabore);

  const rows = [];
  const line = (key, label, sign, values, extra = {}) => {
    const v = values.map(roundMoney);
    rows.push({ key, label, sign, kind: sign === '=' ? 'subtotal' : (sign === '+' ? 'income' : 'expense'), values: v, total: roundMoney(v.reduce((a, b) => a + b, 0)), group: false, parent: null, ...extra });
  };
  const section = (g, label, sign) => {
    const children = [...buckets.get(g).entries()].map(([l, values]) => ({ label: l, values })).sort(byLabel);
    line(g, label, sign, total(g), { group: children.length > 0 });
    for (const c of children) line(`${g}|${c.label}`, c.label, sign, c.values, { parent: g });
  };

  section('operacional', 'RECEITA OPERACIONAL BRUTA', '+');
  section('impostos', 'IMPOSTOS', '-');
  line('liquida', 'RECEITA LÍQUIDA', '=', liquida);
  section('cmv', 'CUSTO MERCADORIAS VENDIDAS - CMV', '-');
  section('custo_vendas', 'CUSTO COM VENDAS', '-');
  line('lucro-bruto', 'LUCRO OPERACIONAL BRUTO', '=', lucroBruto);
  section('administrativas', 'DESPESAS ADMINISTRATIVAS', '-');
  section('financeiras', 'DESPESAS FINANCEIRAS', '-');
  line('lucro-operacional', 'LUCRO OPERACIONAL', '=', lucroOp);
  section('nao_operacional', 'RECEITA NÃO OPERACIONAL LÍQUIDA', '+');
  line('lair', 'LUCRO ANTES DO IR', '=', lair);
  section('ir', 'IR', '-');
  line('lucro-pre-pro-labore', 'LUCRO ANTES DO PRÓ-LABORE', '=', lucroPreProLabore);
  section('pro_labore', 'PRÓ-LABORE', '-');
  line('lucro-liquido', 'LUCRO LÍQUIDO', '=', lucroLiquido);

  return { months, rows };
}
