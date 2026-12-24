// Visão geral dos sites públicos dos clientes ImobGrowth (Triforce › ImobGrowth Sites). Só leitura.

/** Agregados por cliente. Subselects evitam multiplicar linhas entre imóveis e leads. */
export const SITES_OVERVIEW_SQL = `
  SELECT t.slug, t.name, t.status, t.site_enabled, t.custom_domain,
         (SELECT COUNT(*)::int FROM ig_properties p
           WHERE p.tenant_id = t.id AND p.status <> 'hidden' AND p.pending_approval = FALSE) AS properties_on_site,
         (SELECT COUNT(*)::int FROM ig_leads l
           WHERE l.tenant_id = t.id AND l.created_at >= NOW() - INTERVAL '30 days') AS leads_30d,
         (SELECT COUNT(*)::int FROM ig_leads l
           WHERE l.tenant_id = t.id AND l.source = 'form'
             AND l.created_at >= NOW() - INTERVAL '30 days') AS leads_form_30d,
         (SELECT COUNT(*)::int FROM ig_leads l
           WHERE l.tenant_id = t.id AND l.source = 'whatsapp_click'
             AND l.created_at >= NOW() - INTERVAL '30 days') AS leads_whatsapp_30d,
         (SELECT MAX(l.created_at) FROM ig_leads l WHERE l.tenant_id = t.id) AS last_lead_at
    FROM ig_tenants t
   ORDER BY t.name ASC`;

export function mapSiteOverviewRow(r) {
  const props = Number(r.properties_on_site) || 0;
  const leads = Number(r.leads_30d) || 0;
  return {
    slug: r.slug,
    name: r.name,
    status: r.status,
    enabled: r.site_enabled !== false,
    host: r.custom_domain || null,
    propertiesOnSite: props,
    leads30d: leads,
    leadsForm30d: Number(r.leads_form_30d) || 0,
    leadsWhatsapp30d: Number(r.leads_whatsapp_30d) || 0,
    lastLeadAt: r.last_lead_at ? new Date(r.last_lead_at).toISOString() : null,
    leadsPerProperty: props > 0 ? Math.round((leads / props) * 100) / 100 : null,
  };
}
