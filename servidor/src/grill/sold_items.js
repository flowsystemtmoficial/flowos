// Relatório "Itens vendidos" do GrillFlow: regras puras (sem banco) para poder testar.
import { roundMoney } from './driver_settlement.js';
import { normalizeOrigins, normalizeTurn, originOf, turnOfHour } from './sales_period.js';
import { parseOptionGroups } from './menu_options.js';

export const NO_CATEGORY = 'Sem categoria';

/** Lista de categorias do filtro ("a,b" ou array). Vazio = todas. */
export function normalizeCategories(value) {
  const list = Array.isArray(value) ? value : String(value ?? '').split(',');
  return [...new Set(list.map((v) => String(v).trim()).filter(Boolean))];
}

export function categoryOf(row) {
  return String(row.category ?? '').trim() || NO_CATEGORY;
}

const round3 = (n) => Math.round(n * 1000) / 1000;
const percentOf = (part, total) => (total > 0 ? round3((part / total) * 100) : 0);
const byRevenue = (a, b) => b.revenue - a.revenue || a.name.localeCompare(b.name, 'pt-BR');

/**
 * Monta os painéis "Itens" e "Opções".
 * rows: [{ product_name, quantity, unit_price, category, options, modality, order_type, hour }] — uma por linha vendida.
 * Filtros: origins (entrega,retirada,salao,ficha), turn (manha|almoco|jantar) e categories (vazio = todas).
 * groupByCategory: agrupa "items" por categoria em "categories". groupByOptions: no painel Opções, agrupa por produto
 * (produto > opção) em vez de por grupo de opção (grupo > opção).
 */
export function summarizeSoldItems(rows, { origins, turn, categories, groupByCategory = false, groupByOptions = false } = {}) {
  const originList = normalizeOrigins(origins);
  const turnValue = normalizeTurn(turn);
  const categoryList = normalizeCategories(categories).map((c) => c.toLowerCase());

  const itemMap = new Map();
  const optionTree = new Map();
  let optionQty = 0;

  for (const r of rows || []) {
    if (originList.length && !originList.includes(originOf(r))) continue;
    if (turnValue && turnOfHour(r.hour) !== turnValue) continue;
    const category = categoryOf(r);
    if (categoryList.length && !categoryList.includes(category.toLowerCase())) continue;

    const name = String(r.product_name ?? '').trim() || 'Item';
    const qty = Number(r.quantity) || 0;
    const revenue = qty * (Number(r.unit_price) || 0);
    const key = `${category}\u0000${name}`;
    const item = itemMap.get(key) ?? { category, name, qty: 0, revenue: 0 };
    item.qty += qty;
    item.revenue += revenue;
    itemMap.set(key, item);

    for (const o of parseOptionGroups(r.options)) {
      const optName = String(o?.nome ?? '').trim();
      if (!optName) continue;
      const group = String(o?.grupo ?? '').trim() || 'Outros';
      const parentLabel = groupByOptions ? name : group;
      const childLabel = groupByOptions ? `${group}: ${optName}` : optName;
      const extra = qty * (Number(o?.preco) || 0);
      const parent = optionTree.get(parentLabel) ?? { name: parentLabel, qty: 0, revenue: 0, children: new Map() };
      const child = parent.children.get(childLabel) ?? { name: childLabel, qty: 0, revenue: 0 };
      parent.qty += qty;
      parent.revenue += extra;
      child.qty += qty;
      child.revenue += extra;
      parent.children.set(childLabel, child);
      optionTree.set(parentLabel, parent);
      optionQty += qty;
    }
  }

  const all = [...itemMap.values()];
  const totalRevenue = all.reduce((s, i) => s + i.revenue, 0);
  const totalQty = all.reduce((s, i) => s + i.qty, 0);
  const toRow = (i) => ({
    category: i.category,
    name: i.name,
    qty: i.qty,
    revenue: roundMoney(i.revenue),
    percent: percentOf(i.revenue, totalRevenue),
  });
  const items = all.map(toRow).sort(byRevenue);

  const categoriesOut = [];
  if (groupByCategory) {
    const map = new Map();
    for (const i of items) {
      const g = map.get(i.category) ?? { name: i.category, qty: 0, revenue: 0, items: [] };
      g.qty += i.qty;
      g.revenue += i.revenue;
      g.items.push(i);
      map.set(i.category, g);
    }
    for (const g of map.values()) {
      categoriesOut.push({
        name: g.name,
        qty: g.qty,
        revenue: roundMoney(g.revenue),
        percent: percentOf(g.revenue, totalRevenue),
        items: g.items,
      });
    }
    categoriesOut.sort(byRevenue);
  }

  const options = [...optionTree.values()]
    .map((p) => ({
      name: p.name,
      qty: p.qty,
      revenue: roundMoney(p.revenue),
      percent: percentOf(p.qty, optionQty),
      children: [...p.children.values()]
        .map((c) => ({ name: c.name, qty: c.qty, revenue: roundMoney(c.revenue), percent: percentOf(c.qty, optionQty) }))
        .sort((a, b) => b.qty - a.qty || a.name.localeCompare(b.name, 'pt-BR')),
    }))
    .sort((a, b) => b.qty - a.qty || a.name.localeCompare(b.name, 'pt-BR'));

  return {
    items,
    categories: categoriesOut,
    options,
    totals: { qty: totalQty, revenue: roundMoney(totalRevenue), count: items.length },
  };
}
