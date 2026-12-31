import { grillPool } from '../db_grill.js';
import { parseLoggedResult } from '../routes/grill_sync_log_result.js';

export const MUTATION_ID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

let tableReady = null;
function ensureLogTable() {
  tableReady ??= grillPool.query(`
    CREATE TABLE IF NOT EXISTS grill_sync_log (
      client_mutation_id UUID PRIMARY KEY,
      organization_slug VARCHAR(100) NOT NULL,
      device_id VARCHAR(100),
      path VARCHAR(200) NOT NULL,
      result_json JSONB DEFAULT '{}',
      status VARCHAR(50) DEFAULT 'applied',
      created_at TIMESTAMP DEFAULT NOW()
    )
  `).catch((err) => {
    tableReady = null;
    throw err;
  });
  return tableReady;
}

function unwrap(stored) {
  const value = parseLoggedResult(stored);
  return value && typeof value === 'object' && '__value' in value ? value.__value : value;
}

/**
 * Executa a operação uma única vez por client_mutation_id. O id é reservado antes de executar,
 * então duas entregas simultâneas não gravam a venda duas vezes. Se a operação falha, a reserva
 * é liberada para uma nova tentativa.
 */
export async function runOnce({ orgSlug, deviceId, clientMutationId, path }, execute) {
  await ensureLogTable();
  const claim = await grillPool.query(
    `INSERT INTO grill_sync_log (client_mutation_id, organization_slug, device_id, path, status, created_at)
     VALUES ($1,$2,$3,$4,'processing',NOW())
     ON CONFLICT (client_mutation_id) DO NOTHING RETURNING client_mutation_id`,
    [clientMutationId, orgSlug, deviceId || null, path]
  );

  if (claim.rowCount === 0) {
    // Reserva esquecida (servidor reiniciado no meio da operação): retoma depois de 2 minutos.
    const stale = await grillPool.query(
      `UPDATE grill_sync_log SET created_at = NOW()
       WHERE client_mutation_id = $1 AND organization_slug = $2 AND status = 'processing'
         AND created_at < NOW() - INTERVAL '2 minutes' RETURNING client_mutation_id`,
      [clientMutationId, orgSlug]
    );
    if (stale.rowCount === 0) {
      const { rows } = await grillPool.query(
        'SELECT status, result_json FROM grill_sync_log WHERE client_mutation_id = $1 AND organization_slug = $2',
        [clientMutationId, orgSlug]
      );
      if (!rows[0] || rows[0].status === 'processing') {
        const err = new Error('Operação ainda em processamento.');
        err.statusCode = 503;
        err.inProgress = true;
        throw err;
      }
      return { result: unwrap(rows[0].result_json), deduped: true };
    }
  }

  let result;
  try {
    result = await execute();
  } catch (err) {
    await grillPool
      .query(`DELETE FROM grill_sync_log WHERE client_mutation_id = $1 AND status = 'processing'`, [clientMutationId])
      .catch(() => {});
    throw err;
  }

  // A operação já foi gravada: falhar ao anotar o resultado não pode virar erro para o PDV.
  await grillPool
    .query(
      `UPDATE grill_sync_log SET status = 'applied', result_json = $2 WHERE client_mutation_id = $1`,
      [clientMutationId, JSON.stringify({ __value: result ?? null })]
    )
    .catch((err) => console.error('[Grill Sync] Resultado não anotado:', err.message));
  return { result, deduped: false };
}
