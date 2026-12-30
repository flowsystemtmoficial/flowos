/**
 * Só o caixa (e gerente/admin) recebe, dá desconto, cancela ou altera o que já foi lançado.
 * É lista de bloqueio de propósito: donos e contas antigas com outros cargos continuam operando.
 */
const BLOCKED_ROLES = new Set(['grill_garcom', 'grill_cozinheiro']);

export function canHandleMoney(role) {
  return !BLOCKED_ROLES.has(role);
}

export function assertCashier(grillUser) {
  if (canHandleMoney(grillUser?.role)) return;
  const err = new Error('Só o caixa pode fazer esta operação.');
  err.statusCode = 403;
  throw err;
}
