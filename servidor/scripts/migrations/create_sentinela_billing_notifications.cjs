/**
 * Migration: tabelas de lembretes de mensalidade do Sentinela GPS
 * - gt_client_notifications (inbox in-app)
 * - gt_billing_reminder_log (dedupe 10/5/3/1d + overdue diário)
 */
const { Pool } = require('pg');
const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '../../.env') });

let connectionString = process.env.GUARDIAN_DATABASE_URL;
if (connectionString && connectionString.startsWith('"') && connectionString.endsWith('"')) {
  connectionString = connectionString.slice(1, -1);
}

const pool = new Pool({ connectionString });

async function main() {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');

    await client.query(`
      CREATE TABLE IF NOT EXISTS gt_client_notifications (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        client_id UUID NOT NULL REFERENCES gt_clients(id) ON DELETE CASCADE,
        type VARCHAR(50) NOT NULL,
        title TEXT NOT NULL,
        message TEXT NOT NULL,
        reference_id UUID,
        status VARCHAR(20) NOT NULL DEFAULT 'unread',
        created_at TIMESTAMPTZ DEFAULT NOW()
      )
    `);

    await client.query(`
      CREATE INDEX IF NOT EXISTS gt_client_notifications_client_created_idx
      ON gt_client_notifications (client_id, created_at DESC)
    `);

    await client.query(`
      CREATE TABLE IF NOT EXISTS gt_billing_reminder_log (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        invoice_id UUID NOT NULL REFERENCES gt_invoices(id) ON DELETE CASCADE,
        client_id UUID NOT NULL REFERENCES gt_clients(id) ON DELETE CASCADE,
        reminder_kind VARCHAR(32) NOT NULL,
        sent_on DATE NOT NULL,
        email_sent BOOLEAN NOT NULL DEFAULT FALSE,
        push_sent BOOLEAN NOT NULL DEFAULT FALSE,
        notification_id UUID,
        created_at TIMESTAMPTZ DEFAULT NOW()
      )
    `);

    await client.query(`
      CREATE UNIQUE INDEX IF NOT EXISTS gt_billing_reminder_log_once_idx
      ON gt_billing_reminder_log (invoice_id, reminder_kind)
      WHERE reminder_kind <> 'overdue'
    `);

    await client.query(`
      CREATE UNIQUE INDEX IF NOT EXISTS gt_billing_reminder_log_overdue_daily_idx
      ON gt_billing_reminder_log (invoice_id, reminder_kind, sent_on)
      WHERE reminder_kind = 'overdue'
    `);

    await client.query('COMMIT');
    console.log('[OK] Tabelas de lembretes Sentinela GPS criadas.');
  } catch (err) {
    await client.query('ROLLBACK');
    console.error('[FAIL]', err.message);
    process.exitCode = 1;
  } finally {
    client.release();
    await pool.end();
  }
}

main();
