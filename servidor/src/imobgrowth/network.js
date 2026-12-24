// ImobGrowth — Comunidade: imóveis que um cliente compartilha com os outros clientes da plataforma.
// Única consulta que cruza tenants de propósito: lista as colunas uma a uma, sem endereço, CEP,
// proprietário nem observações.

import { imobError } from './core.js';
import { requireManager } from './team.js';

/**
 * Aditivo. Espelhado em scripts/migrations/imobgrowth.sql.
 * Fica fora de ig_properties porque o site público devolve todas as colunas do imóvel.
 */
export const IMOB_NETWORK_SQL = `
ALTER TABLE ig_properties ADD COLUMN IF NOT EXISTS exclusive BOOLEAN NOT NULL DEFAULT FALSE;
CREATE TABLE IF NOT EXISTS ig_network_shares (
  property_id UUID PRIMARY KEY REFERENCES ig_properties(id) ON DELETE CASCADE,
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  commission_percent NUMERIC(5,2),
  shared_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_ig_network_shares_tenant ON ig_network_shares(tenant_id);
`;

function commission(value) {
  if (value === undefined || value === null || value === '') return null;
  const n = Number(String(value).replace(',', '.'));
  if (!Number.isFinite(n) || n < 0 || n > 100) throw imobError('A parceria deve ficar entre 0 e 100%.');
  return n;
}

export function createImobNetwork({ db, getImobTenant, toClient }) {
  /** Imóveis disponíveis compartilhados por outros clientes ativos. */
  async function listNetwork(req, args = {}) {
    const { tenant } = await getImobTenant(req, args);
    const res = await db.query(
      `SELECT p.id, p.title, p.purpose, p.season_unit, p.property_type, p.price, p.condo_fee, p.iptu, p.area_m2,
              p.bedrooms, p.suites, p.bathrooms, p.parking_spots, p.neighborhood, p.city, p.state,
              p.description, p.photo_urls, s.commission_percent, s.shared_at,
              t.name AS tenant_name, t.creci, t.creci_state, t.whatsapp
         FROM ig_network_shares s
         JOIN ig_properties p ON p.id = s.property_id AND p.tenant_id = s.tenant_id
         JOIN ig_tenants t ON t.id = s.tenant_id
        WHERE s.tenant_id <> $1 AND p.status = 'available' AND p.pending_approval = FALSE
          AND t.status = 'active' AND t.payment_status <> 'cancelado'
        ORDER BY s.shared_at DESC LIMIT 300`,
      [tenant.id],
    );
    return res.rows.map(toClient);
  }

  async function listMyShares(req, args = {}) {
    const { tenant } = await getImobTenant(req, args);
    const res = await db.query(
      'SELECT property_id, commission_percent FROM ig_network_shares WHERE tenant_id = $1',
      [tenant.id],
    );
    return res.rows.map(toClient);
  }

  async function setShare(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const { tenant } = ctx;
    if (!args.propertyId) throw imobError('Imóvel é obrigatório.');
    if (args.shared === false) {
      await db.query('DELETE FROM ig_network_shares WHERE property_id = $1 AND tenant_id = $2', [args.propertyId, tenant.id]);
      return true;
    }
    const percent = commission(args.commissionPercent);
    // O SELECT garante que o imóvel é deste cliente.
    const res = await db.query(
      `INSERT INTO ig_network_shares (property_id, tenant_id, commission_percent)
       SELECT id, tenant_id, $3 FROM ig_properties WHERE id = $1 AND tenant_id = $2
       ON CONFLICT (property_id) DO UPDATE SET commission_percent = EXCLUDED.commission_percent`,
      [args.propertyId, tenant.id, percent],
    );
    if (!res.rowCount) throw imobError('Imóvel não encontrado.', 404);
    return true;
  }

  return {
    queries: { 'imob:listNetwork': listNetwork, 'imob:listMyShares': listMyShares },
    mutations: { 'imob:setShare': setShare },
  };
}
