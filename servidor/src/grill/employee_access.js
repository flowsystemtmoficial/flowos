// Permissões por usuário do GrillFlow: lista de módulos liberados (null = padrão do cargo).
// As chaves espelham GrillAccess.PermissionGroups no desktop (grillflow-csharp).

export const GRILL_PERMISSION_GROUPS = {
  Vendas: ['Caixa', 'Mesas', 'Comandas', 'Delivery', 'Clientes', 'DarDesconto'],
  Produtos: ['Categorias', 'Variacoes', 'Opcoes', 'Produtos', 'PrecosLote'],
  'Opções da loja': [
    'AreasEntrega', 'CanaisVenda', 'Configuracoes', 'Cupons', 'DadosLoja', 'DadosFiscais',
    'Entregadores', 'Garcons', 'MesasCadastro', 'MotivosCancelamento', 'StatusVenda', 'Turnos', 'Usuarios',
  ],
  Financeiro: [
    'AcertoEntregadores', 'AcertoGarcons', 'Contas', 'CategoriasFin', 'Lancamentos', 'Fornecedores',
    'FrentesCaixa', 'FormasPagamento', 'MetodosPagamento',
  ],
  Estoque: ['GruposIngrediente', 'MovEstoque', 'FichaTecnica', 'Ingredientes', 'NotasEntrada', 'OrdemCompra'],
  Relatórios: [
    'RelCupons', 'RelDre', 'RelFluxoCaixa', 'RelItensConsumidos', 'RelItensVendidos', 'RelListaCompras',
    'RelPosicaoEstoque', 'RelVendasEntrega', 'RelVendasPagamento', 'RelVendasPeriodo',
  ],
  'Dashboard Franquia': ['FranFaturamento', 'FranCanais'],
};

export const GRILL_PERMISSION_KEYS = new Set(Object.values(GRILL_PERMISSION_GROUPS).flat());

const ORG_ADMIN_ROLES = new Set(['grill_admin', 'flowos_admin', 'admin']);

export function isGrillOrgAdmin(role) {
  return ORG_ADMIN_ROLES.has(role);
}

/** Desconto: administrador sempre; os demais só com "DarDesconto" marcado (lista nula = não). */
export function canGiveDiscount(role, permissions) {
  if (isGrillOrgAdmin(role)) return true;
  if (role === 'grill_garcom' || role === 'grill_cozinheiro') return false;
  return Array.isArray(permissions) && permissions.includes('DarDesconto');
}

/** Handlers de gestão da loja: garçom, caixa e cozinha recebem 403 (o app só escondia as telas). */
export const GRILL_ADMIN_ONLY_PATHS = [
  'grill:createMenuItem', 'grill:updateMenuItem', 'grill:removeMenuItem', 'grill:toggleMenuItemStatus',
  'grill:saveOptionGroup', 'grill:removeOptionGroup',
  'grill:createMenuCategory', 'grill:updateMenuCategory', 'grill:removeMenuCategory',
  'grill:setMenuCategoryActive', 'grill:reorderMenuCategories',
  'adminAuth:createEmployeeAccount', 'grill:createEmployee', 'grill:editEmployee', 'grill:removeEmployee', 'grill:toggleEmployeeStatus',
  'grill:getEmployeeDetail', 'grill:addTransaction', 'grill:getFinanceData', 'grill:getStrategicData',
];

/** Envolve os handlers da lista (no próprio mapa). Sem usuário, quem responde é o handler original. */
export function restrictToOrgAdmin(handlers, getUser, paths = GRILL_ADMIN_ONLY_PATHS) {
  for (const path of paths) {
    const handler = handlers[path];
    if (!handler) continue;
    handlers[path] = async (req, args) => {
      const user = await getUser(req);
      if (user && !isGrillOrgAdmin(user.role)) {
        const err = new Error('Apenas administradores podem fazer isso.');
        err.statusCode = 403;
        throw err;
      }
      return handler(req, args);
    };
  }
  return handlers;
}

/** `null`/`undefined` → null (padrão do cargo). Lista → lista única só com chaves conhecidas. */
export function normalizePermissions(input) {
  if (input == null) return null;
  if (!Array.isArray(input)) throw new Error('Permissões inválidas.');
  const out = [];
  for (const raw of input) {
    const key = String(raw ?? '').trim();
    if (!GRILL_PERMISSION_KEYS.has(key)) throw new Error(`Permissão desconhecida: ${key}`);
    if (!out.includes(key)) out.push(key);
  }
  return out;
}

/** Lê o JSONB de auth_users.grill_permissions de forma tolerante (nunca lança). */
export function parseStoredPermissions(value) {
  if (value == null) return null;
  let parsed = value;
  if (typeof value === 'string') {
    try { parsed = JSON.parse(value); } catch { return null; }
  }
  if (!Array.isArray(parsed)) return null;
  return parsed.filter((k) => GRILL_PERMISSION_KEYS.has(k));
}

export function validateNewPassword(password) {
  const value = String(password ?? '');
  if (value.length < 6) throw new Error('A senha deve ter pelo menos 6 caracteres.');
  if (value.length > 100) throw new Error('A senha é longa demais.');
  return value;
}
