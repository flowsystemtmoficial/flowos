// Dia do movimento (turno do caixa): tudo que acontece num turno conta no dia em que o caixa abriu,
// então a venda de 0h30 fica na noite anterior. Datas do banco são UTC sem fuso; Brasília é -3h.

/** Dia do movimento em SQL. Sem caixa gravado, usa a própria hora com a noite virando às 5h. */
export function businessDateSql(caixaAlias, timestampExpr) {
  return `COALESCE((${caixaAlias}.opened_at - interval '3 hours')::date, (${timestampExpr} - interval '8 hours')::date)`;
}

/** "AAAA-MM-DD" ou null quando não veio filtro. */
export function normalizeBusinessDate(raw) {
  const value = String(raw ?? '').trim();
  if (!value) return null;
  if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) throw new Error('Data inválida (use AAAA-MM-DD)');
  return value;
}
