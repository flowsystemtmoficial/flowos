import admin from 'firebase-admin';
import { fitflowPool } from './db_fitflow.js';
import {
  PAYMENT_PENDING_WINDOW_SQL,
  PAYMENT_LATE_WINDOW_SQL,
} from './fitflow_billing_helpers.js';

function formatDateOnly(value) {
  if (!value) return '';
  if (typeof value === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(value.trim())) {
    return value.trim();
  }
  const d = value instanceof Date ? value : new Date(value);
  if (Number.isNaN(d.getTime())) return '';
  const year = d.getUTCFullYear();
  const month = String(d.getUTCMonth() + 1).padStart(2, '0');
  const day = String(d.getUTCDate()).padStart(2, '0');
  return `${year}-${month}-${day}`;
}

function formatDateBr(value) {
  const iso = formatDateOnly(value);
  if (!iso || !iso.includes('-')) return iso || '—';
  const [y, m, d] = iso.split('-');
  return `${d}/${m}/${y}`;
}

function todayDateOnlyLocal() {
  return new Intl.DateTimeFormat('en-CA', {
    timeZone: 'America/Fortaleza',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(new Date());
}

function pendingBillingCopy(dueDate, amount) {
  const dueIso = formatDateOnly(dueDate);
  const dueBr = formatDateBr(dueDate) || '—';
  if (dueIso && dueIso === todayDateOnlyLocal()) {
    return {
      title: 'Mensalidade vence hoje',
      message: `Lembrete: sua mensalidade de ${amount} vence hoje (${dueBr}).`,
    };
  }
  return {
    title: 'Mensalidade em aberto',
    message: `Sua mensalidade de ${amount} com vencimento em ${dueBr} ainda está em aberto.`,
  };
}

export async function ensureFitNotificationsTable() {
  await fitflowPool.query(`
    CREATE TABLE IF NOT EXISTS fit_notifications (
      id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
      organization_id UUID NOT NULL,
      member_id UUID,
      user_email VARCHAR(255) NOT NULL,
      type VARCHAR(50) NOT NULL,
      title TEXT NOT NULL,
      message TEXT NOT NULL,
      reference_id UUID,
      status VARCHAR(20) NOT NULL DEFAULT 'unread',
      created_at TIMESTAMPTZ DEFAULT NOW()
    )
  `);
  await fitflowPool.query(`
    CREATE UNIQUE INDEX IF NOT EXISTS fit_notifications_dedupe_idx
    ON fit_notifications (LOWER(user_email), type, reference_id)
    WHERE reference_id IS NOT NULL
  `);
  await fitflowPool.query(`
    CREATE INDEX IF NOT EXISTS fit_notifications_email_created_idx
    ON fit_notifications (LOWER(user_email), created_at DESC)
  `);
}

function formatBrlFromCents(cents) {
  const value = Number(cents || 0) / 100;
  return value.toLocaleString('pt-BR', { style: 'currency', currency: 'BRL' });
}

export async function sendFitflowPushToEmail(email, title, body, data = {}) {
  const normalized = String(email || '').toLowerCase().trim();
  if (!normalized) return { sent: 0 };

  try {
    if (!admin.apps || admin.apps.length === 0) {
      console.warn('[FitFlow FCM] Firebase Admin não inicializado — push ignorado.');
      return { sent: 0 };
    }

    const tokenRes = await fitflowPool.query(
      `SELECT DISTINCT device_token
       FROM fit_device_tokens
       WHERE LOWER(user_email) = $1`,
      [normalized]
    );
    const tokens = tokenRes.rows.map((r) => r.device_token).filter(Boolean);
    if (tokens.length === 0) return { sent: 0 };

    const dataPayload = {};
    for (const [key, value] of Object.entries(data || {})) {
      if (value != null) dataPayload[String(key)] = String(value);
    }

    const response = await admin.messaging().sendEachForMulticast({
      tokens,
      notification: { title, body },
      data: dataPayload,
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

    return { sent: response.successCount || 0, failureCount: response.failureCount || 0 };
  } catch (err) {
    console.error('[FitFlow FCM] Erro ao enviar push:', err.message);
    return { sent: 0, error: err.message };
  }
}

/**
 * Cria notificação in-app. Se já existir (mesmo email+type+reference), não duplica.
 * @returns {{ created: boolean, id?: string }}
 */
export async function createFitNotification({
  organizationId,
  memberId,
  userEmail,
  type,
  title,
  message,
  referenceId = null,
  sendPush = false,
  allowDailyRepeat = false,
}) {
  const email = String(userEmail || '').toLowerCase().trim();
  if (!email || !organizationId || !type || !title) {
    return { created: false };
  }

  if (referenceId) {
    const existing = await fitflowPool.query(
      `SELECT id,
              (created_at AT TIME ZONE 'America/Fortaleza')::date = (NOW() AT TIME ZONE 'America/Fortaleza')::date AS created_today
       FROM fit_notifications
       WHERE LOWER(user_email) = $1 AND type = $2 AND reference_id = $3
       LIMIT 1`,
      [email, type, referenceId]
    );
    if (existing.rows.length > 0) {
      const row = existing.rows[0];
      if (allowDailyRepeat && type === 'billing_late' && !row.created_today) {
        await fitflowPool.query(
          `UPDATE fit_notifications
           SET title = $1, message = $2, status = 'unread', created_at = NOW()
           WHERE id = $3`,
          [title, message, row.id]
        );
        if (sendPush) {
          await sendFitflowPushToEmail(email, title, message, {
            type,
            notificationId: row.id || '',
            referenceId: referenceId || '',
          });
        }
        return { created: true, id: row.id };
      }
      return { created: false, id: row.id };
    }
  }

  const insert = await fitflowPool.query(
    `INSERT INTO fit_notifications
       (organization_id, member_id, user_email, type, title, message, reference_id, status, created_at)
     VALUES ($1, $2, $3, $4, $5, $6, $7, 'unread', NOW())
     RETURNING id`,
    [organizationId, memberId || null, email, type, title, message, referenceId]
  );

  const id = insert.rows[0]?.id;
  if (sendPush) {
    await sendFitflowPushToEmail(email, title, message, {
      type,
      notificationId: id || '',
      referenceId: referenceId || '',
    });
  }

  return { created: true, id };
}

export async function listFitNotificationsForEmail(email, { limit = 50 } = {}) {
  const normalized = String(email || '').toLowerCase().trim();
  if (!normalized) return [];

  const res = await fitflowPool.query(
    `SELECT id, type, title, message, status, reference_id, created_at
     FROM fit_notifications
     WHERE LOWER(user_email) = $1
     ORDER BY created_at DESC
     LIMIT $2`,
    [normalized, limit]
  );

  return res.rows.map((r) => ({
    _id: r.id,
    type: r.type,
    title: r.title,
    message: r.message,
    status: r.status,
    referenceId: r.reference_id,
    _creationTime: r.created_at ? new Date(r.created_at).getTime() : Date.now(),
  }));
}

export async function countUnreadFitNotifications(email) {
  const normalized = String(email || '').toLowerCase().trim();
  if (!normalized) return 0;
  const res = await fitflowPool.query(
    `SELECT COUNT(*)::int AS count
     FROM fit_notifications
     WHERE LOWER(user_email) = $1 AND status = 'unread'`,
    [normalized]
  );
  return res.rows[0]?.count || 0;
}

export async function markAllFitNotificationsRead(email) {
  const normalized = String(email || '').toLowerCase().trim();
  if (!normalized) return { success: true, updated: 0 };
  const res = await fitflowPool.query(
    `UPDATE fit_notifications
     SET status = 'read'
     WHERE LOWER(user_email) = $1 AND status = 'unread'`,
    [normalized]
  );
  return { success: true, updated: res.rowCount || 0 };
}

/** Garante notifs de mensalidade pendente/atrasada para um aluno (sem re-push). */
export async function syncBillingNotificationsForMember({
  organizationId,
  memberId,
  userEmail,
  sendPush = false,
}) {
  if (!organizationId || !memberId || !userEmail) return { created: 0 };

  const lateRes = await fitflowPool.query(
    `SELECT p.id, p.due_date, p.expected_amount, m.name, m.email
     FROM payments p
     JOIN members m ON m.id = p.member_id
     WHERE p.member_id = $1
       AND m.organization_id = $2
       AND ${PAYMENT_LATE_WINDOW_SQL}`,
    [memberId, organizationId]
  );

  const pendingRes = await fitflowPool.query(
    `SELECT p.id, p.due_date, p.expected_amount, m.name, m.email
     FROM payments p
     JOIN members m ON m.id = p.member_id
     WHERE p.member_id = $1
       AND m.organization_id = $2
       AND ${PAYMENT_PENDING_WINDOW_SQL}`,
    [memberId, organizationId]
  );

  let created = 0;

  for (const row of lateRes.rows) {
    const due = formatDateBr(row.due_date) || '—';
    const amount = formatBrlFromCents(row.expected_amount);
    const result = await createFitNotification({
      organizationId,
      memberId,
      userEmail: row.email || userEmail,
      type: 'billing_late',
      title: 'Mensalidade em atraso',
      message: `Sua mensalidade de ${amount} venceu em ${due}. Regularize para manter o acesso em dia.`,
      referenceId: row.id,
      sendPush,
    });
    if (result.created) created += 1;
  }

  for (const row of pendingRes.rows) {
    const amount = formatBrlFromCents(row.expected_amount);
    const copy = pendingBillingCopy(row.due_date, amount);
    const result = await createFitNotification({
      organizationId,
      memberId,
      userEmail: row.email || userEmail,
      type: 'billing_pending',
      title: copy.title,
      message: copy.message,
      referenceId: row.id,
      sendPush,
    });
    if (result.created) created += 1;
  }

  return { created };
}

/** Dispara lembretes para todos os alunos late/pending do CT (inbox + push). */
export async function triggerOrgBillingReminders(organizationId) {
  if (!organizationId) {
    return { success: true, lateSent: 0, pendingSent: 0, pushSent: 0 };
  }

  const lateRes = await fitflowPool.query(
    `SELECT DISTINCT ON (m.id) m.id AS member_id, m.name, m.email, p.id AS payment_id, p.due_date, p.expected_amount
     FROM members m
     JOIN payments p ON p.member_id = m.id
     WHERE m.organization_id = $1
       AND m.status = 'active'
       AND ${PAYMENT_LATE_WINDOW_SQL}
     ORDER BY m.id, p.due_date DESC`,
    [organizationId]
  );

  const pendingRes = await fitflowPool.query(
    `SELECT DISTINCT ON (m.id) m.id AS member_id, m.name, m.email, p.id AS payment_id, p.due_date, p.expected_amount
     FROM members m
     JOIN payments p ON p.member_id = m.id
     WHERE m.organization_id = $1
       AND m.status = 'active'
       AND ${PAYMENT_PENDING_WINDOW_SQL}
     ORDER BY m.id, p.due_date DESC`,
    [organizationId]
  );

  let lateSent = 0;
  let pendingSent = 0;
  let pushSent = 0;

  for (const row of lateRes.rows) {
    if (!row.email) continue;
    const due = formatDateBr(row.due_date) || '—';
    const amount = formatBrlFromCents(row.expected_amount);
    const result = await createFitNotification({
      organizationId,
      memberId: row.member_id,
      userEmail: row.email,
      type: 'billing_late',
      title: 'Mensalidade em atraso',
      message: `Olá ${row.name?.split(' ')[0] || ''}, sua mensalidade de ${amount} venceu em ${due}. Regularize para manter o acesso em dia.`.replace(/\s+/g, ' ').trim(),
      referenceId: row.payment_id,
      sendPush: true,
      allowDailyRepeat: true,
    });
    if (result.created) {
      lateSent += 1;
      pushSent += 1;
    }
  }

  for (const row of pendingRes.rows) {
    if (!row.email) continue;
    const amount = formatBrlFromCents(row.expected_amount);
    const copy = pendingBillingCopy(row.due_date, amount);
    const firstName = row.name?.split(' ')[0] || '';
    const result = await createFitNotification({
      organizationId,
      memberId: row.member_id,
      userEmail: row.email,
      type: 'billing_pending',
      title: copy.title,
      message: `Olá ${firstName}, ${copy.message.charAt(0).toLowerCase()}${copy.message.slice(1)}`.replace(/\s+/g, ' ').trim(),
      referenceId: row.payment_id,
      sendPush: true,
    });
    if (result.created) {
      pendingSent += 1;
      pushSent += 1;
    }
  }

  return { success: true, lateSent, pendingSent, pushSent };
}

export async function countBillingRemindersSentToday(organizationId) {
  if (!organizationId) return 0;
  const res = await fitflowPool.query(
    `SELECT COUNT(*)::int AS count
     FROM fit_notifications
     WHERE organization_id = $1
       AND type IN ('billing_late', 'billing_pending')
       AND created_at::date = CURRENT_DATE`,
    [organizationId]
  );
  return res.rows[0]?.count || 0;
}

function isProvisionalEmail(email) {
  const e = String(email || '').toLowerCase();
  return e.endsWith('@phone.fitflow.local') || e.endsWith('@member.fitflow');
}

/** E-mails de admin/owner do CT (users + members). */
export async function listOrgAdminEmails(organizationId) {
  if (!organizationId) return [];

  const [usersRes, membersRes] = await Promise.all([
    fitflowPool.query(
      `SELECT DISTINCT LOWER(email) AS email
       FROM users
       WHERE organization_id = $1
         AND email IS NOT NULL AND TRIM(email) <> ''
         AND (
           LOWER(COALESCE(role::text, '')) IN ('admin', 'fitflow_admin', 'owner', 'dono')
           OR role = 'Admin'
         )`,
      [organizationId]
    ),
    fitflowPool.query(
      `SELECT DISTINCT LOWER(email) AS email
       FROM members
       WHERE organization_id = $1
         AND email IS NOT NULL AND TRIM(email) <> ''
         AND (roles::text[] && ARRAY['admin','owner','dono']::text[])`,
      [organizationId]
    ),
  ]);

  const emails = new Set();
  for (const row of [...usersRes.rows, ...membersRes.rows]) {
    const email = row.email?.toLowerCase()?.trim();
    if (email && !isProvisionalEmail(email)) emails.add(email);
  }
  return Array.from(emails);
}

export async function notifyOrgAdmins({
  organizationId,
  type,
  title,
  message,
  referenceId = null,
  sendPush = true,
}) {
  const emails = await listOrgAdminEmails(organizationId);
  let created = 0;
  for (const email of emails) {
    // Digest diário: 1 por admin/dia (sem reference_id)
    if (!referenceId && ['admin_billing_digest', 'communications_digest'].includes(type)) {
      const existing = await fitflowPool.query(
        `SELECT id FROM fit_notifications
         WHERE organization_id = $1
           AND LOWER(user_email) = $2
           AND type = $3
           AND created_at::date = CURRENT_DATE
         LIMIT 1`,
        [organizationId, email, type]
      );
      if (existing.rows.length > 0) continue;
    }

    const result = await createFitNotification({
      organizationId,
      memberId: null,
      userEmail: email,
      type,
      title,
      message,
      referenceId,
      sendPush,
    });
    if (result.created) created += 1;
  }
  return { created, recipients: emails.length };
}

export async function notifyAdminsNewStudent({ organizationId, studentName, studentId }) {
  const name = studentName || 'Novo aluno';
  return notifyOrgAdmins({
    organizationId,
    type: 'admin_new_student',
    title: 'Novo aluno cadastrado',
    message: `${name} acabou de se cadastrar no app.`,
    referenceId: studentId || null,
    sendPush: true,
  });
}

export async function notifyAdminsPaymentPaid({
  organizationId,
  paymentId,
  memberName,
  amountCents,
  paymentType,
  paymentMethod,
}) {
  const amount = formatBrlFromCents(amountCents);
  const typeLabel =
    paymentType === 'daily'
      ? 'diária'
      : paymentType === 'event'
        ? 'evento'
        : paymentType === 'store'
          ? 'loja'
          : 'mensalidade';
  const method =
    paymentMethod === 'pix' || !paymentMethod
      ? 'PIX'
      : String(paymentMethod).toUpperCase();
  const who = memberName || 'Aluno';

  return notifyOrgAdmins({
    organizationId,
    type: 'admin_payment_paid',
    title: `${method} pago`,
    message: `${who} pagou ${amount} (${typeLabel}).`,
    referenceId: paymentId || null,
    sendPush: true,
  });
}

/** Prévia diária de atrasados / vencendo hoje — 1 notificação por admin/dia. */
export async function syncAdminBillingDigest(organizationId) {
  if (!organizationId) return { created: 0 };

  const [lateRes, pendingRes] = await Promise.all([
    fitflowPool.query(
      `SELECT COUNT(*)::int AS count
       FROM members m
       JOIN payments p ON p.member_id = m.id
       WHERE m.organization_id = $1
         AND m.status = 'active'
         AND ${PAYMENT_LATE_WINDOW_SQL}`,
      [organizationId]
    ),
    fitflowPool.query(
      `SELECT COUNT(*)::int AS count
       FROM members m
       JOIN payments p ON p.member_id = m.id
       WHERE m.organization_id = $1
         AND m.status = 'active'
         AND ${PAYMENT_PENDING_WINDOW_SQL}`,
      [organizationId]
    ),
  ]);

  const lateCount = lateRes.rows[0]?.count || 0;
  const pendingCount = pendingRes.rows[0]?.count || 0;
  if (lateCount === 0 && pendingCount === 0) return { created: 0, lateCount, pendingCount };

  const parts = [];
  if (lateCount > 0) parts.push(`${lateCount} em atraso`);
  if (pendingCount > 0) parts.push(`${pendingCount} vencendo/hoje em aberto`);

  return {
    ...(await notifyOrgAdmins({
      organizationId,
      type: 'admin_billing_digest',
      title: 'Prévia financeira do dia',
      message: `Há ${parts.join(' e ')} na academia. Abra Automação WhatsApp para disparar lembretes.`,
      referenceId: null,
      sendPush: lateCount > 0, // push só se tem atraso (mais urgente)
    })),
    lateCount,
    pendingCount,
  };
}
