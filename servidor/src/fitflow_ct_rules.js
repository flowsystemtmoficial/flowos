// Regras de quais CTs do FitFlow são clientes da FGA. Sem banco nem segredos: a cobrança
// (fitflow_fga_billing_helpers.js) e o resumo da BU FightGrowth usam a mesma regra.
export const FGA_LATE_GRACE_DAYS = 3;

export function getFgaExcludedOrgSlugs() {
  const slugs = new Set(['padrao']);
  const opem = (process.env.OPEM_ORGANIZATION_SLUG || 'opemitapipoca').toLowerCase().trim();
  if (opem) slugs.add(opem);
  for (const raw of (process.env.FGA_EXCLUDED_ORG_SLUGS || '').split(',')) {
    const slug = raw.trim().toLowerCase();
    if (slug) slugs.add(slug);
  }
  return slugs;
}

export function isFgaManagedCt(org) {
  if (!org) return false;
  const slug = String(org.slug || org.subdomain || '').toLowerCase();
  if (getFgaExcludedOrgSlugs().has(slug)) return false;
  const businessType = String(org.business_type || '').toLowerCase();
  const lifecycle = String(org.lifecycle_status || '').toLowerCase();
  if (businessType === 'event' || businessType === 'system') return false;
  if (lifecycle === 'event' || lifecycle === 'system') return false;
  return true;
}
