// Regras da transferência entre frentes de caixa (sem banco: o handler só aplica o resultado).

export function normalizeTransferAmount(raw) {
  const amount = Math.round(Number(raw) * 100) / 100;
  if (!Number.isFinite(amount) || amount <= 0) throw new Error('Informe um valor de transferência maior que zero.');
  return amount;
}

/**
 * from/to: linhas de grill_caixas (id, status, current_balance, organization_slug).
 * Devolve o valor normalizado ou lança com a mensagem para o operador.
 */
export function assertTransferAllowed({ amount, from, to, orgSlug }) {
  const value = normalizeTransferAmount(amount);
  if (!from || from.status !== 'aberto') throw new Error('Sua frente de caixa não está aberta.');
  if (!to || to.organization_slug !== orgSlug) throw new Error('Frente de caixa de destino não encontrada.');
  if (to.status !== 'aberto') throw new Error('A frente de caixa de destino já está fechada.');
  if (String(from.id) === String(to.id)) throw new Error('Escolha outra frente de caixa como destino.');
  if (value > Number(from.current_balance)) {
    throw new Error(`Saldo insuficiente para transferir (saldo: ${Number(from.current_balance).toFixed(2)}).`);
  }
  return value;
}
