// Quem pode alterar o cadastro da loja (preços, áreas de entrega, cupons...): só administradores.

export const STORE_ADMIN_ROLES = new Set(['grill_admin', 'flowos_admin', 'admin']);

export function isStoreAdminRole(role) {
  return STORE_ADMIN_ROLES.has(role);
}
