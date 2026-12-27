// Tabelas do painel de gestão do ChefGrowth (chamados, aparelhos, catálogo de planos e auditoria). Só aditivo.
import { auditSql } from '../admin_db/engine.js';
import { ensureGrillAdminSchema } from './platform_admin.js';

const GRILL_PANEL_SQL = `
CREATE TABLE IF NOT EXISTS grill_support_tickets (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_slug VARCHAR(255) NOT NULL,
  opened_by VARCHAR(255),
  subject VARCHAR(140) NOT NULL,
  message TEXT NOT NULL,
  status VARCHAR(10) NOT NULL DEFAULT 'open',
  admin_reply TEXT,
  replied_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_grill_support_tickets_org ON grill_support_tickets(organization_slug, created_at DESC);
CREATE TABLE IF NOT EXISTS grill_app_clients (
  organization_slug VARCHAR(255) NOT NULL,
  device_id VARCHAR(64) NOT NULL,
  channel VARCHAR(12) NOT NULL DEFAULT 'web',
  app_version VARCHAR(30),
  version_code INTEGER,
  os VARCHAR(40),
  first_seen_at TIMESTAMPTZ DEFAULT NOW(),
  last_seen_at TIMESTAMPTZ DEFAULT NOW(),
  PRIMARY KEY (organization_slug, device_id)
);
CREATE TABLE IF NOT EXISTS grill_plan_catalog (
  id SMALLINT PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  draft JSONB,
  published JSONB,
  published_at TIMESTAMPTZ,
  published_by VARCHAR(160),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);
`;

/** `gt_invoices`, `gt_leads` e `auth_users` moram no banco global: a auditoria precisa existir lá também. */
export function createGrillPanelSchema({ grillPool, pool }) {
  let ready = null;
  return function ensureGrillPanelSchema() {
    if (!ready) {
      ready = (async () => {
        await ensureGrillAdminSchema(grillPool);
        await grillPool.query(GRILL_PANEL_SQL + auditSql('grill_admin_audit'));
        await pool.query(auditSql('grill_admin_audit'));
      })().catch((err) => {
        ready = null; // tenta de novo na próxima chamada
        throw err;
      });
    }
    return ready;
  };
}
