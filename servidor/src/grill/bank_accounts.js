// Contas financeiras do GrillFlow (Cofre, Banco, Itaú…): cadastro simples com ícone.
export const BANK_ACCOUNT_ICONS = ['cofre', 'banco', 'carteira', 'cartao'];
export const DEFAULT_BANK_ACCOUNT = { name: 'Cofre', icon: 'cofre' };
const NAME_MAX = 60;

/** Valida a conta recebida do app: nome obrigatório (até 60) e ícone conhecido (padrão: banco). */
export function normalizeBankAccount(args) {
  const name = typeof args?.name === 'string' ? args.name.replace(/\s+/g, ' ').trim() : '';
  if (!name) throw new Error('Informe o nome da conta');
  if (name.length > NAME_MAX) throw new Error(`O nome deve ter até ${NAME_MAX} caracteres`);
  const icon = String(args?.icon ?? '').toLowerCase();
  return { name, icon: BANK_ACCOUNT_ICONS.includes(icon) ? icon : 'banco' };
}
