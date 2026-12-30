// Painel de gestão do FightGrowth (`fit:*`): chamados, planos, banco de dados e aparelhos das academias.
import { fitflowPool } from '../../db_fitflow.js';
import { pool } from '../../db.js';
import { requireFlowosAdmin } from '../../fitflow_fga_billing_helpers.js';
import { createFitPanelSchema } from '../../fitflow/panel_schema.js';
import { createFitTicketHandlers } from '../../fitflow/support_tickets.js';
import { createFitCatalog } from '../../fitflow/plan_catalog.js';
import { createFitDatabase } from '../../fitflow/database.js';
import { getFitflowUser } from './helpers.js';

const ready = createFitPanelSchema({ fitflowPool, pool });
const deps = { fitflowPool, pool, ready, requireAdmin: async (req) => requireFlowosAdmin(req) };
const tickets = createFitTicketHandlers({ ...deps, getUser: getFitflowUser });
const catalog = createFitCatalog(deps);
const db = createFitDatabase(deps);

/** Mesmo formato de `grill:adminListAppClients`; o registro continua em `app_clients:heartbeat`. */
async function adminListAppClients(req) {
  requireFlowosAdmin(req);
  const res = await fitflowPool.query(
    `SELECT c.device_id, c.channel, c.app_version, c.last_seen_at, o.slug, o.name
       FROM fit_app_clients c JOIN organizations o ON o.id = c.organization_id
      ORDER BY c.last_seen_at DESC
      LIMIT 500`,
  );
  return res.rows.map((r) => ({
    deviceId: r.device_id,
    channel: r.channel,
    appVersion: r.app_version,
    lastSeenAt: r.last_seen_at,
    tenantSlug: r.slug,
    tenantName: r.name || r.slug,
  }));
}

export const panelQueries = {
  ...tickets.queries,
  ...catalog.queries,
  'fit:adminListAppClients': adminListAppClients,
  'fit:adminDbTables': db.adminDbTables,
  'fit:adminDbRows': db.adminDbRows,
  'fit:adminDbDeletePreview': db.adminDbDeletePreview,
};

export const panelMutations = {
  ...tickets.mutations,
  ...catalog.mutations,
  'fit:adminDbSave': db.adminDbSave,
  'fit:adminDbDelete': db.adminDbDelete,
};
