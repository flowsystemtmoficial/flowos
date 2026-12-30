// Tabelas do painel de gestão do FightGrowth (chamados, catálogo de planos e auditoria). Só aditivo.
import { auditSql } from '../admin_db/engine.js';

const PANEL_SQL = `
CREATE TABLE IF NOT EXISTS fit_support_tickets (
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
CREATE INDEX IF NOT EXISTS idx_fit_support_tickets_org ON fit_support_tickets(organization_slug, created_at DESC);
CREATE TABLE IF NOT EXISTS fit_plan_catalog (
  id SMALLINT PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  draft JSONB,
  published JSONB,
  published_at TIMESTAMPTZ,
  published_by VARCHAR(160),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);
`;

/** `gt_leads` e `auth_users` moram no banco global: a auditoria precisa existir lá também. */
export function createFitPanelSchema({ fitflowPool, pool }) {
  let ready = null;
  return function ensureFitPanelSchema() {
    if (!ready) {
      ready = (async () => {
        await fitflowPool.query(PANEL_SQL + auditSql('fit_admin_audit'));
        await pool.query(auditSql('fit_admin_audit'));
      })().catch((err) => {
        ready = null; // tenta de novo na próxima chamada
        throw err;
      });
    }
    return ready;
  };
}
