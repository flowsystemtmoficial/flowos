// ============================================================
// Lembretes de mensalidade — Sentinela GPS
// 10 / 5 / 3 / 1 dia antes + atrasado (todo dia)
// Canais: e-mail (Resend) + inbox in-app + push FCM (tópicos dos veículos)
// ============================================================
import admin from 'firebase-admin';
import { pool } from './db.js';
import { sendEmail } from './email.js';

const TZ = 'America/Fortaleza';
const MILESTONE_DAYS = new Set([10, 5, 3, 1]);
const BILLING_APP_URL = process.env.SENTINELA_BILLING_URL || 'https://sentinelagps.vercel.app/billing';

export async function ensureSentinelaBillingNotificationTables() {
  await pool.query(`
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
  await pool.query(`
    CREATE INDEX IF NOT EXISTS gt_client_notifications_client_created_idx
    ON gt_client_notifications (client_id, created_at DESC)
  `);
  await pool.query(`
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
  await pool.query(`
    CREATE UNIQUE INDEX IF NOT EXISTS gt_billing_reminder_log_once_idx
    ON gt_billing_reminder_log (invoice_id, reminder_kind)
    WHERE reminder_kind <> 'overdue'
  `);
  await pool.query(`
    CREATE UNIQUE INDEX IF NOT EXISTS gt_billing_reminder_log_overdue_daily_idx
    ON gt_billing_reminder_log (invoice_id, reminder_kind, sent_on)
    WHERE reminder_kind = 'overdue'
  `);
}

function todayInTz(timeZone = TZ) {
  return new Intl.DateTimeFormat('en-CA', {
    timeZone,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(new Date());
}

function formatDateOnly(value) {
  if (!value) return '';
  if (typeof value === 'string' && /^\d{4}-\d{2}-\d{2}/.test(value.trim())) {
    return value.trim().slice(0, 10);
  }
  const d = value instanceof Date ? value : new Date(value);
  if (Number.isNaN(d.getTime())) return '';
  const year = d.getFullYear();
  const month = String(d.getMonth() + 1).padStart(2, '0');
  const day = String(d.getDate()).padStart(2, '0');
  return `${year}-${month}-${day}`;
}

function formatDateBr(value) {
  const iso = formatDateOnly(value);
  if (!iso || !iso.includes('-')) return '—';
  const [y, m, d] = iso.split('-');
  return `${d}/${m}/${y}`;
}

function calendarDaysUntil(dueDate, todayIso = todayInTz()) {
  const dueIso = formatDateOnly(dueDate);
  if (!dueIso || !todayIso) return null;
  const dueMs = Date.parse(`${dueIso}T12:00:00`);
  const todayMs = Date.parse(`${todayIso}T12:00:00`);
  if (Number.isNaN(dueMs) || Number.isNaN(todayMs)) return null;
  return Math.round((dueMs - todayMs) / (1000 * 60 * 60 * 24));
}

function formatBrl(amount) {
  const value = Number(amount || 0);
  return value.toLocaleString('pt-BR', { style: 'currency', currency: 'BRL' });
}

function resolveReminder(daysUntil) {
  if (daysUntil == null) return null;
  if (MILESTONE_DAYS.has(daysUntil)) {
    return { kind: `d${daysUntil}`, daysUntil };
  }
  if (daysUntil <= 0) {
    return { kind: 'overdue', daysUntil };
  }
  return null;
}

function buildCopy({ daysUntil, amount, dueBr, firstName, invoiceType }) {
  const name = firstName || 'cliente';
  const label = invoiceType === 'installation'
    ? 'taxa de instalação'
    : 'mensalidade';
  const money = formatBrl(amount);

  if (daysUntil > 0) {
    return {
      title: `Mensalidade vence em ${daysUntil} dia${daysUntil === 1 ? '' : 's'}`,
      message: `Olá ${name}, sua ${label} de ${money} vence em ${dueBr} (faltam ${daysUntil} dia${daysUntil === 1 ? '' : 's'}). Pague no app para manter o rastreamento ativo.`,
      emailSubject: `Sentinela GPS — lembrete: vencimento em ${daysUntil} dia${daysUntil === 1 ? '' : 's'}`,
    };
  }
  if (daysUntil === 0) {
    return {
      title: 'Mensalidade vence hoje',
      message: `Olá ${name}, sua ${label} de ${money} vence hoje (${dueBr}). Regularize o pagamento no app para evitar bloqueio.`,
      emailSubject: 'Sentinela GPS — mensalidade vence hoje',
    };
  }
  const overdueDays = Math.abs(daysUntil);
  return {
    title: 'Mensalidade em atraso',
    message: `Olá ${name}, sua ${label} de ${money} está atrasada há ${overdueDays} dia${overdueDays === 1 ? '' : 's'} (venceu em ${dueBr}). Regularize agora para manter o acesso ao Sentinela GPS.`,
    emailSubject: `Sentinela GPS — mensalidade em atraso (${overdueDays}d)`,
  };
}

function buildEmailHtml({ title, message, dueBr, amount }) {
  return `
    <div style="font-family: sans-serif; max-width: 560px; margin: 0 auto; padding: 24px; border: 1px solid #1f2937; border-radius: 12px; background: #0b0c10; color: #e5e7eb;">
      <h2 style="color: #00E5FF; text-align: center; margin: 0 0 20px;">Sentinela GPS</h2>
      <h3 style="color: #fff; margin: 0 0 12px;">${title}</h3>
      <p style="line-height: 1.5; margin: 0 0 16px;">${message}</p>
      <p style="margin: 0 0 8px;"><strong>Valor:</strong> ${formatBrl(amount)}</p>
      <p style="margin: 0 0 24px;"><strong>Vencimento:</strong> ${dueBr}</p>
      <div style="text-align: center; margin: 28px 0;">
        <a href="${BILLING_APP_URL}" style="display: inline-block; background: #00E5FF; color: #0b0c10; text-decoration: none; font-weight: 700; padding: 12px 22px; border-radius: 8px;">
          Pagar no app
        </a>
      </div>
      <hr style="border: none; border-top: 1px solid #1f2937; margin: 24px 0;" />
      <p style="font-size: 12px; color: #9ca3af; text-align: center; margin: 0;">
        Sentinela GPS — cobrança automática de mensalidade
      </p>
    </div>
  `;
}

async function alreadySent({ invoiceId, kind, sentOn }) {
  if (kind === 'overdue') {
    const res = await pool.query(
      `SELECT id FROM gt_billing_reminder_log
       WHERE invoice_id = $1 AND reminder_kind = 'overdue' AND sent_on = $2::date
       LIMIT 1`,
      [invoiceId, sentOn]
    );
    return res.rows.length > 0;
  }
  const res = await pool.query(
    `SELECT id FROM gt_billing_reminder_log
     WHERE invoice_id = $1 AND reminder_kind = $2
     LIMIT 1`,
    [invoiceId, kind]
  );
  return res.rows.length > 0;
}

async function createClientNotification({ clientId, type, title, message, referenceId }) {
  const res = await pool.query(
    `INSERT INTO gt_client_notifications (client_id, type, title, message, reference_id, status, created_at)
     VALUES ($1, $2, $3, $4, $5, 'unread', NOW())
     RETURNING id`,
    [clientId, type, title, message, referenceId]
  );
  return res.rows[0]?.id || null;
}

async function sendPushToClientVehicles(clientId, title, body) {
  if (!admin.apps || admin.apps.length === 0) {
    return { sent: 0 };
  }

  const vehiclesRes = await pool.query(
    `SELECT DISTINCT v.id
     FROM gt_vehicles v
     INNER JOIN gt_trackers t ON t.vehicle_id = v.id
     WHERE v.client_id = $1
       AND COALESCE(t.lifecycle_status, 'instalado') = 'instalado'`,
    [clientId]
  );

  let sent = 0;
  for (const row of vehiclesRes.rows) {
    try {
      await admin.messaging().send({
        notification: { title, body },
        topic: `vehicle_${row.id}`,
        data: {
          type: 'billing_reminder',
          route: '/billing',
        },
        android: {
          notification: {
            sound: 'default',
            clickAction: 'FLUTTER_NOTIFICATION_CLICK',
          },
        },
        apns: {
          payload: { aps: { sound: 'default' } },
        },
      });
      sent += 1;
    } catch (err) {
      console.error(`[Sentinela Billing] FCM falhou vehicle_${row.id}:`, err.message);
    }
  }
  return { sent };
}

async function processInvoiceReminder(row, sentOn) {
  const daysUntil = calendarDaysUntil(row.due_date, sentOn);
  const reminder = resolveReminder(daysUntil);
  if (!reminder) return { skipped: true };

  const { kind } = reminder;
  if (await alreadySent({ invoiceId: row.id, kind, sentOn })) {
    return { skipped: true, reason: 'already_sent' };
  }

  const firstName = String(row.client_name || '').trim().split(/\s+/)[0] || '';
  const dueBr = formatDateBr(row.due_date);
  const copy = buildCopy({
    daysUntil: reminder.daysUntil,
    amount: row.amount,
    dueBr,
    firstName,
    invoiceType: row.invoice_type,
  });

  const notifType = kind === 'overdue' ? 'billing_overdue' : `billing_${kind}`;
  let notificationId = null;
  let emailSent = false;
  let pushSent = false;

  try {
    notificationId = await createClientNotification({
      clientId: row.client_id,
      type: notifType,
      title: copy.title,
      message: copy.message,
      referenceId: row.id,
    });
  } catch (err) {
    console.error('[Sentinela Billing] Erro ao criar notificação in-app:', err.message);
  }

  if (row.client_email) {
    try {
      await sendEmail({
        to: row.client_email,
        subject: copy.emailSubject,
        html: buildEmailHtml({
          title: copy.title,
          message: copy.message,
          dueBr,
          amount: row.amount,
        }),
        text: `${copy.title}\n\n${copy.message}\n\nPagar: ${BILLING_APP_URL}`,
      });
      emailSent = true;
    } catch (err) {
      console.error(`[Sentinela Billing] E-mail falhou para ${row.client_email}:`, err.message);
    }
  }

  try {
    const push = await sendPushToClientVehicles(row.client_id, copy.title, copy.message);
    pushSent = push.sent > 0;
  } catch (err) {
    console.error('[Sentinela Billing] Push falhou:', err.message);
  }

  try {
    await pool.query(
      `INSERT INTO gt_billing_reminder_log (
         invoice_id, client_id, reminder_kind, sent_on, email_sent, push_sent, notification_id
       ) VALUES ($1, $2, $3, $4::date, $5, $6, $7)
       ON CONFLICT DO NOTHING`,
      [row.id, row.client_id, kind, sentOn, emailSent, pushSent, notificationId]
    );
  } catch (err) {
    console.error('[Sentinela Billing] Erro ao gravar log:', err.message);
  }

  return {
    sent: true,
    kind,
    emailSent,
    pushSent,
    notificationId,
    invoiceId: row.id,
  };
}

/**
 * Varre faturas pending do Sentinela e dispara lembretes do dia.
 */
export async function runSentinelaBillingReminders({ dryRun = false } = {}) {
  await ensureSentinelaBillingNotificationTables();
  const sentOn = todayInTz();

  const invoicesRes = await pool.query(
    `SELECT i.id, i.client_id, i.amount, i.due_date, i.invoice_type, i.notes,
            c.email AS client_email, c.name AS client_name
     FROM gt_invoices i
     INNER JOIN gt_clients c ON c.id = i.client_id
     WHERE i.status = 'pending'
       AND i.due_date IS NOT NULL
       AND c.email IS NOT NULL
       AND TRIM(c.email) <> ''
       AND COALESCE(i.notes, '') NOT LIKE 'barberflow:%'
       AND COALESCE(i.notes, '') NOT LIKE 'grillflow:%'
     ORDER BY i.due_date ASC`
  );

  const summary = {
    scanned: invoicesRes.rows.length,
    sent: 0,
    emailSent: 0,
    pushSent: 0,
    skipped: 0,
    byKind: {},
    dryRun,
    sentOn,
  };

  for (const row of invoicesRes.rows) {
    const daysUntil = calendarDaysUntil(row.due_date, sentOn);
    const reminder = resolveReminder(daysUntil);
    if (!reminder) {
      summary.skipped += 1;
      continue;
    }

    if (dryRun) {
      summary.byKind[reminder.kind] = (summary.byKind[reminder.kind] || 0) + 1;
      summary.sent += 1;
      continue;
    }

    const result = await processInvoiceReminder(row, sentOn);
    if (result.skipped) {
      summary.skipped += 1;
      continue;
    }
    summary.sent += 1;
    if (result.emailSent) summary.emailSent += 1;
    if (result.pushSent) summary.pushSent += 1;
    summary.byKind[result.kind] = (summary.byKind[result.kind] || 0) + 1;
  }

  return summary;
}

export async function listClientNotifications(clientId, { limit = 50 } = {}) {
  if (!clientId) return [];
  const res = await pool.query(
    `SELECT id, client_id, type, title, message, reference_id, status, created_at
     FROM gt_client_notifications
     WHERE client_id = $1
     ORDER BY created_at DESC
     LIMIT $2`,
    [clientId, Math.min(Number(limit) || 50, 100)]
  );
  return res.rows;
}

export async function acknowledgeClientNotification(clientId, notificationId) {
  const res = await pool.query(
    `UPDATE gt_client_notifications
     SET status = 'read'
     WHERE id = $1 AND client_id = $2 AND status = 'unread'`,
    [notificationId, clientId]
  );
  return { success: true, updated: res.rowCount || 0 };
}

export async function acknowledgeAllClientNotifications(clientId) {
  const res = await pool.query(
    `UPDATE gt_client_notifications
     SET status = 'read'
     WHERE client_id = $1 AND status = 'unread'`,
    [clientId]
  );
  return { success: true, updated: res.rowCount || 0 };
}
