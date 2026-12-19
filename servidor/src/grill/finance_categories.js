// Categorias financeiras do GrillFlow: classificam receitas e despesas dos lançamentos.

import { normalizeDreGroup } from './dre.js';

export const FINANCE_CATEGORY_TYPES = ['receita', 'despesa'];
const MAX_NAME = 60;

export const DEFAULT_FINANCE_CATEGORIES = [
  { name: 'Vendas', type: 'receita' },
  { name: 'Outras receitas', type: 'receita' },
  { name: 'Fornecedores', type: 'despesa' },
  { name: 'Salários', type: 'despesa' },
  { name: 'Aluguel', type: 'despesa' },
  { name: 'Energia e água', type: 'despesa' },
  { name: 'Impostos', type: 'despesa', dreGroup: 'impostos' },
  { name: 'Outras despesas', type: 'despesa' },
];

/** Cor da categoria: `#RRGGBB` (minúsculo) ou null quando vazia/ausente. */
export function normalizeCategoryColor(value) {
  const v = typeof value === 'string' ? value.trim() : '';
  if (!v) return null;
  if (!/^#[0-9a-fA-F]{6}$/.test(v)) throw new Error('Cor inválida (use #RRGGBB)');
  return v.toLowerCase();
}

export function normalizeFinanceCategory(args) {
  const name = typeof args?.name === 'string' ? args.name.replace(/\s+/g, ' ').trim() : '';
  if (!name) throw new Error('Informe o nome da categoria');
  if (name.length > MAX_NAME) throw new Error(`O nome da categoria deve ter até ${MAX_NAME} caracteres`);
  const type = String(args?.type ?? '').trim().toLowerCase();
  if (!FINANCE_CATEGORY_TYPES.includes(type)) throw new Error('Tipo inválido (receita ou despesa)');
  return { name, type, dreGroup: normalizeDreGroup(args?.dreGroup) };
}
