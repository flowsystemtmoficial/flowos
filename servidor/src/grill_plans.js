// Preços dos planos GrillFlow (R$/mês). Fonte única: cobrança (`grill_routes.js`) e MRR do Growth Restaurante.
export const GRILL_PLAN_AMOUNT = {
  basic: 70,
  premium: 99.90,
};

// Valor gravado em `auth_users.grill_os_plan` → chave de `GRILL_PLAN_AMOUNT`.
export const GRILL_PLAN_ENUM = {
  basic: 'GrillOsPlan.pdvOnly',
  premium: 'GrillOsPlan.allAccess',
};

export const grillPlanKeyFromEnum = (value) =>
  Object.entries(GRILL_PLAN_ENUM).find(([, v]) => v === value)?.[0] || null;
