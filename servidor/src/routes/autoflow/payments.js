// InfinityPay, cobrança por WhatsApp, lembretes e notificações.
import crypto from 'crypto';
import { autoPool } from '../../db_auto.js';
import { sendEmail } from '../../email.js';
import {
  todayBrazil, whatsappUrl, chargeMessage, installmentLabel, formatBrl, formatDatePtBr,
} from '../../autoflow/rules.js';
import {
  createCheckoutLink, verifyHandle, checkPayment, normalizeHandle, formatPhone, MIN_PRICE_CENTS,
} from '../../autoflow/infinitypay_checkout.js';
import {
  autoRow, adminOf, getAutoflowUser, findOwned, withTx, ruleError, notifyAdmins,
} from './helpers.js';
import { refreshSaleCompletion } from './sales.js';

const ACCOUNT_COLUMNS = 'id, agency_id, status, handle, due_reminders_enabled, created_at, updated_at';
const INSTALLMENT_NOT_FOUND = 'Parcela não encontrada.';

async function connectedAccount(agencyId) {
  const res = await autoPool.query(
    "SELECT * FROM auto_infinitypay_accounts WHERE agency_id = $1 AND status = 'connected'",
    [agencyId]
  );
  return res.rows[0] || null;
}

async function latestCharge(installmentId) {
  const res = await autoPool.query(
    'SELECT * FROM auto_payment_charges WHERE installment_id = $1 AND order_nsu IS NOT NULL ORDER BY created_at DESC LIMIT 1',
    [installmentId]
  );
  return res.rows[0] || null;
}

const chargeRow = (row) => {
  if (!row) return null;
  const { raw_last_event: _raw, ...charge } = row;
  return autoRow(charge);
};

// Reaproveita o link em aberto quando o valor não mudou; senão cria outro.
export async function ensureCharge(agencyId, installmentId) {
  const account = await connectedAccount(agencyId);
  if (!account) throw ruleError('Conta InfinityPay não conectada.');
  const installment = await findOwned(autoPool, 'auto_vehicle_installments', installmentId, agencyId, INSTALLMENT_NOT_FOUND);
  if (installment.status === 'paid') throw ruleError('Esta parcela já foi paga.');
  if (installment.status === 'cancelled') throw ruleError('Esta parcela foi cancelada.');

  const existing = await latestCharge(installment.id);
  if (existing?.status === 'created' && existing.amount === installment.expected_amount) return existing;

  const amountCents = Math.round(installment.expected_amount * 100);
  if (amountCents < MIN_PRICE_CENTS) throw ruleError('Valor mínimo para cobrança InfinityPay é R$ 1,00.');
  const client = (await autoPool.query('SELECT name, email, phone FROM auto_clients WHERE id = $1', [installment.client_id])).rows[0];

  const orderNsu = `af_${crypto.randomUUID()}`;
  const url = await createCheckoutLink({
    handle: account.handle,
    orderNsu,
    amountCents,
    description: installmentLabel(installment.installment_number),
    customer: client && {
      name: client.name || undefined,
      email: client.email || undefined,
      phone_number: formatPhone(client.phone),
    },
  });
  const res = await autoPool.query(
    `INSERT INTO auto_payment_charges (agency_id, installment_id, amount, status, order_nsu, checkout_url)
     VALUES ($1,$2,$3,'created',$4,$5) RETURNING *`,
    [agencyId, installment.id, installment.expected_amount, orderNsu, url]
  );
  return res.rows[0];
}

async function markChargePaid(charge, { paidAmountCents, captureMethod }) {
  await withTx(async (db) => {
    const amount = paidAmountCents == null ? charge.amount : paidAmountCents / 100;
    await db.query(
      `UPDATE auto_payment_charges SET status = 'paid', paid_amount = $1, capture_method = $2, paid_at = NOW(), updated_at = NOW()
       WHERE id = $3 AND status <> 'paid'`,
      [amount, captureMethod, charge.id]
    );
    const res = await db.query(
      `UPDATE auto_vehicle_installments SET status = 'paid', paid_amount = $1, payment_method = $2, paid_at = NOW(), updated_at = NOW()
       WHERE id = $3 AND status IN ('pending', 'overdue') RETURNING sale_id`,
      [amount, captureMethod, charge.installment_id]
    );
    if (res.rows[0]) await refreshSaleCompletion(db, res.rows[0].sale_id);
  });
}

// Só dá baixa depois de a própria InfinityPay confirmar o pagamento.
async function confirmCharge(charge, hints = {}) {
  const account = await autoPool.query('SELECT handle FROM auto_infinitypay_accounts WHERE agency_id = $1', [charge.agency_id]);
  if (!account.rows[0]?.handle) return false;
  const result = await checkPayment({ handle: account.rows[0].handle, orderNsu: charge.order_nsu, ...hints });
  if (!result.paid) return false;
  if (result.paidAmountCents != null && result.paidAmountCents < Math.round(charge.amount * 100)) return false;
  await markChargePaid(charge, result);
  return true;
}

export async function handleInfinityPayEvent(payload) {
  const orderNsu = String(payload?.order_nsu || '');
  if (!orderNsu) return { status: 'ignored' };
  const res = await autoPool.query('SELECT * FROM auto_payment_charges WHERE order_nsu = $1', [orderNsu]);
  const charge = res.rows[0];
  if (!charge) return { status: 'ignored' };
  const paid = await confirmCharge(charge, {
    transactionNsu: payload.transaction_nsu,
    slug: payload.invoice_slug,
  });
  await autoPool.query('UPDATE auto_payment_charges SET raw_last_event = $1 WHERE id = $2', [JSON.stringify(payload), charge.id]);
  return { status: paid ? 'processed' : 'not_paid' };
}

export const paymentQueries = {
  'infinityPay:getAccount': async (req) => {
    const agencyId = await adminOf(req);
    const res = await autoPool.query(`SELECT ${ACCOUNT_COLUMNS} FROM auto_infinitypay_accounts WHERE agency_id = $1`, [agencyId]);
    return autoRow(res.rows[0]);
  },

  'autoflow:charge': async (req, args) => {
    const agencyId = await adminOf(req);
    await findOwned(autoPool, 'auto_vehicle_installments', args.installmentId, agencyId, INSTALLMENT_NOT_FOUND);
    return chargeRow(await latestCharge(args.installmentId));
  },

  // Prefixo 'autoflow:' pra não colidir com 'notifications:list' do FitFlow.
  'autoflow:notifications': async (req) => {
    const user = await getAutoflowUser(req);
    if (!user) return [];
    const res = await autoPool.query(
      'SELECT * FROM auto_notifications WHERE user_email = $1 ORDER BY created_at DESC LIMIT 50',
      [user.email]
    );
    return res.rows.map(autoRow);
  },
};

async function markNotifications(req, id = null) {
  const user = await getAutoflowUser(req);
  if (!user) return { updated: 0 };
  const res = await autoPool.query(
    `UPDATE auto_notifications SET status = 'read'
     WHERE user_email = $1 AND status = 'unread' AND ($2::uuid IS NULL OR id = $2)`,
    [user.email, id]
  );
  return { updated: res.rowCount };
}

export const paymentMutations = {
  'infinityPay:connectAccount': async (req, args) => {
    const agencyId = await adminOf(req);
    const handle = normalizeHandle(args.handle);
    if (!/^[a-z0-9_.-]{2,60}$/.test(handle)) throw ruleError('InfiniteTag inválida.');
    const res = await autoPool.query(
      `INSERT INTO auto_infinitypay_accounts (agency_id, status, handle)
       VALUES ($1, 'connected', $2)
       ON CONFLICT (agency_id) DO UPDATE SET status = 'connected', handle = EXCLUDED.handle, api_key = NULL, updated_at = NOW()
       RETURNING ${ACCOUNT_COLUMNS}`,
      [agencyId, handle]
    );
    return autoRow(res.rows[0]);
  },

  'infinityPay:disconnectAccount': async (req) => {
    const agencyId = await adminOf(req);
    await autoPool.query("UPDATE auto_infinitypay_accounts SET status = 'disconnected', updated_at = NOW() WHERE agency_id = $1", [agencyId]);
    return { disconnected: true };
  },

  'autoflow:setDueReminders': async (req, args) => {
    const agencyId = await adminOf(req);
    await autoPool.query('UPDATE auto_infinitypay_accounts SET due_reminders_enabled = $1, updated_at = NOW() WHERE agency_id = $2',
      [args.enabled === true, agencyId]);
    return { updated: true };
  },

  'autoflow:notificationRead': (req, args) => markNotifications(req, args.id),
  'autoflow:notificationsReadAll': (req) => markNotifications(req),

  'autoflow:notificationsClear': async (req) => {
    const user = await getAutoflowUser(req);
    if (!user) return { removed: 0 };
    const res = await autoPool.query('DELETE FROM auto_notifications WHERE user_email = $1', [user.email]);
    return { removed: res.rowCount };
  },
};

export const paymentActions = {
  'infinityPay:createCharge': async (req, args) => {
    const agencyId = await adminOf(req);
    return chargeRow(await ensureCharge(agencyId, args.installmentId));
  },

  'autoflow:verifyHandle': async (req, args) => {
    await adminOf(req);
    await verifyHandle(args.handle);
    return { valid: true };
  },

  'autoflow:refreshPayment': async (req, args) => {
    const agencyId = await adminOf(req);
    await findOwned(autoPool, 'auto_vehicle_installments', args.installmentId, agencyId, INSTALLMENT_NOT_FOUND);
    const charge = await latestCharge(args.installmentId);
    if (!charge) return { paid: false };
    return { paid: charge.status === 'paid' || (await confirmCharge(charge)) };
  },

  // Monta o link do WhatsApp; inclui o link de pagamento se a InfinityPay estiver conectada.
  'autoflow:whatsappCharge': async (req, args) => {
    const agencyId = await adminOf(req);
    const installment = await findOwned(autoPool, 'auto_vehicle_installments', args.installmentId, agencyId, INSTALLMENT_NOT_FOUND);
    const client = (await autoPool.query('SELECT name, phone FROM auto_clients WHERE id = $1', [installment.client_id])).rows[0];
    if (!client?.phone?.trim()) throw ruleError('Cadastre o telefone do cliente para cobrar no WhatsApp.');
    const vehicle = (await autoPool.query('SELECT name FROM auto_vehicles WHERE id = $1', [installment.vehicle_id])).rows[0];
    const charge = (await connectedAccount(agencyId)) ? await ensureCharge(agencyId, installment.id) : null;
    const message = chargeMessage({
      clientName: client.name,
      installmentNumber: installment.installment_number,
      amount: installment.expected_amount,
      dueDate: installment.due_date,
      vehicleName: vehicle?.name,
      checkoutUrl: charge?.checkout_url,
    });
    return { url: whatsappUrl(client.phone, message) };
  },
};

const escapeHtml = (value) => String(value ?? '')
  .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');

// E-mails de 10/5/3/1 dias antes do vencimento.
async function sendUpcomingReminders(today) {
  let sent = 0;
  for (const days of [10, 5, 3, 1]) {
    const label = `d-${days}`;
    const res = await autoPool.query(
      `SELECT i.*, c.name AS client_name, c.email AS client_email, v.name AS vehicle_name
       FROM auto_vehicle_installments i
       JOIN auto_clients c ON c.id = i.client_id
       LEFT JOIN auto_vehicles v ON v.id = i.vehicle_id
       WHERE i.status = 'pending' AND i.due_date = $1::date + $2::int
         AND i.due_reminder_sent_for IS DISTINCT FROM $3`,
      [today, days, label]
    );
    for (const row of res.rows) {
      if (!row.client_email) continue;
      try {
        await sendEmail({
          to: row.client_email,
          subject: `Parcela do veículo ${row.vehicle_name || ''} vence em ${days} dia(s)`,
          html: `<p>Olá ${escapeHtml(row.client_name)},</p><p>A ${installmentLabel(row.installment_number).toLowerCase()} do seu veículo `
            + `(${escapeHtml(row.vehicle_name)}) no valor de ${formatBrl(row.expected_amount)} vence em ${days} dia(s), no dia ${formatDatePtBr(row.due_date)}.</p>`,
        });
        await autoPool.query('UPDATE auto_vehicle_installments SET due_reminder_sent_for = $1 WHERE id = $2', [label, row.id]);
        sent++;
      } catch (err) {
        console.error('[AutoFlow Reminders] Erro ao enviar e-mail:', err.message);
      }
    }
  }
  return sent;
}

// No dia do vencimento: link de pagamento ao cliente e aviso aos admins (InfinityPay conectada).
async function sendDueTodayReminders(today) {
  const res = await autoPool.query(
    `SELECT i.*, c.name AS client_name, c.email AS client_email, v.name AS vehicle_name
     FROM auto_vehicle_installments i
     JOIN auto_infinitypay_accounts a ON a.agency_id = i.agency_id AND a.status = 'connected' AND a.due_reminders_enabled
     JOIN auto_clients c ON c.id = i.client_id
     LEFT JOIN auto_vehicles v ON v.id = i.vehicle_id
     WHERE i.status = 'pending' AND i.due_date = $1::date AND i.due_reminder_sent_for IS DISTINCT FROM $1::text`,
    [today]
  );
  let sent = 0;
  for (const row of res.rows) {
    try {
      const charge = await ensureCharge(row.agency_id, row.id);
      const label = installmentLabel(row.installment_number);
      if (row.client_email) {
        await sendEmail({
          to: row.client_email,
          subject: `${label} vence hoje — AutoFlow`,
          html: `<p>Olá, ${escapeHtml(row.client_name)}!</p><p>Sua <strong>${label}</strong> no valor de <strong>${formatBrl(row.expected_amount)}</strong> vence hoje.</p>`
            + `<p><a href="${escapeHtml(charge.checkout_url)}">Clique aqui para pagar com Pix ou cartão</a></p>`,
        });
      }
      await notifyAdmins(row.agency_id, {
        title: 'Parcela vence hoje',
        message: `${label} de ${row.client_name} (${formatDatePtBr(row.due_date)}). Use Cobrar no WhatsApp se o cliente não pagar por e-mail.`,
        link: row.vehicle_name ? `/autoflow/veiculos/${row.vehicle_id}` : `/autoflow/clientes/${row.client_id}`,
      });
      await autoPool.query('UPDATE auto_vehicle_installments SET due_reminder_sent_for = $1 WHERE id = $2', [today, row.id]);
      sent++;
    } catch (err) {
      console.error('[AutoFlow Reminders] Falha no lembrete do dia:', row.id, err.message);
    }
  }
  return sent;
}

export async function runAutoflowInstallmentReminders() {
  const today = todayBrazil();
  const upcoming = await sendUpcomingReminders(today);
  const dueToday = await sendDueTodayReminders(today);
  await autoPool.query(
    "UPDATE auto_vehicle_installments SET status = 'overdue', updated_at = NOW() WHERE status = 'pending' AND due_date < $1::date",
    [today]
  );
  return { sent: upcoming + dueToday };
}
