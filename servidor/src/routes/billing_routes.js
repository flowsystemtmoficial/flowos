import crypto from 'crypto';
import { pool } from '../db.js';
import { toConvex, getUserEmailFromRequest, isTrackerAdmin } from './convex_emu_core.js';
import { createPixPayment } from '../mercadopago.js';
import { generateFirstInstallationInvoice, generateNextMonthlyInvoice, syncPlatformAccessFromGtInvoice } from '../billing_helpers.js';
import {
  ensureSentinelaBillingNotificationTables,
  listClientNotifications,
  acknowledgeClientNotification,
  acknowledgeAllClientNotifications,
  runSentinelaBillingReminders,
} from '../sentinela_billing_notifications.js';

ensureSentinelaBillingNotificationTables().catch((err) => {
  console.error('[Sentinela Billing] Erro ao garantir tabelas de notificação:', err.message);
});

async function resolveClientIdFromRequest(req) {
  const email = await getUserEmailFromRequest(req);
  if (!email) return null;
  const clientRes = await pool.query('SELECT id FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
  return clientRes.rows[0]?.id || null;
}

export const billingQueries = {
  'gt_notifications:list': async (req, args) => {
    const clientId = await resolveClientIdFromRequest(req);
    if (!clientId) return [];
    const rows = await listClientNotifications(clientId, { limit: args?.limit || 50 });
    return rows.map((row) => toConvex(row));
  },
  'gt_billing:getSubscription': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) {
      throw new Error('Não autenticado');
    }
    const clientRes = await pool.query('SELECT id FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
    if (clientRes.rows.length === 0) {
      return null;
    }

    const clientId = clientRes.rows[0].id;
    const subRes = await pool.query(
      "SELECT * FROM gt_subscriptions WHERE client_id = $1 AND status = 'active' ORDER BY expires_at DESC LIMIT 1",
      [clientId]
    );
    const sub = subRes.rows.length > 0 ? toConvex(subRes.rows[0]) : null;

    const overdueRes = await pool.query(
      `SELECT due_date, invoice_type FROM gt_invoices
       WHERE client_id = $1 AND status = 'pending'
       ORDER BY due_date ASC LIMIT 1`,
      [clientId]
    );

    let isBlocked = false;
    let daysOverdue = 0;
    let hasPendingInvoice = overdueRes.rows.length > 0;
    let pendingDueDate = null;

    if (hasPendingInvoice && overdueRes.rows[0].due_date) {
      const dueDate = new Date(overdueRes.rows[0].due_date);
      const now = new Date();
      const dueDayUtc = Date.UTC(dueDate.getUTCFullYear(), dueDate.getUTCMonth(), dueDate.getUTCDate());
      const nowDayUtc = Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate());
      daysOverdue = Math.floor((nowDayUtc - dueDayUtc) / (1000 * 60 * 60 * 24));
      isBlocked = daysOverdue >= 1;
      pendingDueDate = dueDate.getTime();
    }

    const paidRes = await pool.query(
      "SELECT id FROM gt_invoices WHERE client_id = $1 AND status = 'paid' LIMIT 1",
      [clientId]
    );
    const isFirstAccess = paidRes.rows.length === 0;

    const firstInvRes = await pool.query(
      "SELECT id FROM gt_invoices WHERE client_id = $1 AND is_first_invoice = TRUE LIMIT 1",
      [clientId]
    );
    const hasInstallationInvoice = firstInvRes.rows.length > 0;

    if (isFirstAccess) {
      isBlocked = true;
    }

    return sub ? {
      ...sub,
      isBlocked,
      daysOverdue,
      hasPendingInvoice,
      pendingDueDate,
      isFirstAccess,
      hasInstallationInvoice
    } : {
      _id: null,
      status: 'inactive',
      isBlocked,
      daysOverdue,
      hasPendingInvoice,
      pendingDueDate,
      isFirstAccess,
      hasInstallationInvoice
    };
  },

  'gt_billing:checkOverdueStatus': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) {
      return { isBlocked: false, daysOverdue: 0, hasPendingInvoice: false, isFirstAccess: false, hasInstallationInvoice: false };
    }
    const clientRes = await pool.query('SELECT id FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
    if (clientRes.rows.length === 0) {
      return { isBlocked: false, daysOverdue: 0, hasPendingInvoice: false, isFirstAccess: false, hasInstallationInvoice: false };
    }

    const clientId = clientRes.rows[0].id;
    const overdueRes = await pool.query(
      `SELECT due_date FROM gt_invoices
       WHERE client_id = $1 AND status = 'pending'
       ORDER BY due_date ASC LIMIT 1`,
      [clientId]
    );
    let isBlocked = false;
    let daysOverdue = 0;
    const hasPendingInvoice = overdueRes.rows.length > 0;
    let pendingDueDate = null;
    if (hasPendingInvoice && overdueRes.rows[0].due_date) {
      const dueDate = new Date(overdueRes.rows[0].due_date);
      const now = new Date();
      const dueDayUtc = Date.UTC(dueDate.getUTCFullYear(), dueDate.getUTCMonth(), dueDate.getUTCDate());
      const nowDayUtc = Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate());
      daysOverdue = Math.floor((nowDayUtc - dueDayUtc) / (1000 * 60 * 60 * 24));
      isBlocked = daysOverdue >= 1;
      pendingDueDate = dueDate.getTime();
    }

    const paidRes = await pool.query(
      "SELECT id FROM gt_invoices WHERE client_id = $1 AND status = 'paid' LIMIT 1",
      [clientId]
    );
    const isFirstAccess = paidRes.rows.length === 0;

    const firstInvRes = await pool.query(
      "SELECT id FROM gt_invoices WHERE client_id = $1 AND is_first_invoice = TRUE LIMIT 1",
      [clientId]
    );
    const hasInstallationInvoice = firstInvRes.rows.length > 0;

    if (isFirstAccess) {
      isBlocked = true;
    }

    return { isBlocked, daysOverdue, hasPendingInvoice, pendingDueDate, isFirstAccess, hasInstallationInvoice };
  },

  'gt_billing:getInvoices': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) {
      throw new Error('Não autenticado');
    }
    const clientRes = await pool.query('SELECT id FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
    if (clientRes.rows.length === 0) {
      return [];
    } else {
      const clientId = clientRes.rows[0].id;
      const invRes = await pool.query(
        "SELECT * FROM gt_invoices WHERE client_id = $1 ORDER BY due_date DESC NULLS LAST, created_at DESC",
        [clientId]
      );
      return invRes.rows.map(row => toConvex(row));
    }
  },

  'gt_billing:listAllInvoices': async (req, args) => {
    try {
      // gt_invoices é compartilhada com GrillFlow/BarberFlow, que marcam suas próprias
      // mensalidades com o prefixo "grillflow:"/"barberflow:" em notes — excluímos aqui
      // para que a tela financeira do Sentinela GPS mostre só faturas do próprio produto.
      const invRes = await pool.query(
        `SELECT i.*, c.name as "clientName", c.email as "clientEmail", s.plan as "planName"
         FROM gt_invoices i
         LEFT JOIN gt_clients c ON i.client_id = c.id
         LEFT JOIN gt_subscriptions s ON i.subscription_id = s.id
         WHERE COALESCE(i.notes, '') NOT LIKE 'grillflow:%'
           AND COALESCE(i.notes, '') NOT LIKE 'barberflow:%'
         ORDER BY i.created_at DESC`
      );
      return invRes.rows.map(row => toConvex(row));
    } catch (e) {
      console.error('[Convex Emu] Erro ao buscar todas as invoices:', e.message);
      return [];
    }
  }
};

export const billingMutations = {
  'gt_notifications:acknowledge': async (req, args) => {
    const clientId = await resolveClientIdFromRequest(req);
    if (!clientId) throw new Error('Não autenticado');
    const id = args?.id || args?.notificationId;
    if (!id) throw new Error('ID da notificação é obrigatório');
    return acknowledgeClientNotification(clientId, id);
  },

  'gt_notifications:acknowledgeAll': async (req, args) => {
    const clientId = await resolveClientIdFromRequest(req);
    if (!clientId) throw new Error('Não autenticado');
    return acknowledgeAllClientNotifications(clientId);
  },

  /** Admin: dispara o job de lembretes sob demanda */
  'gt_billing:runReminders': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email || !(await isTrackerAdmin(email))) {
      throw new Error('Não autorizado');
    }
    return runSentinelaBillingReminders({ dryRun: !!args?.dryRun });
  },

  'gt_billing:createPayment': async (req, args) => {
    const email = await getUserEmailFromRequest(req);
    if (!email) {
      throw new Error('Não autenticado');
    }
    const clientRes = await pool.query('SELECT * FROM gt_clients WHERE email = $1 LIMIT 1', [email]);
    if (clientRes.rows.length === 0) {
      throw new Error('Cliente não encontrado.');
    }
    const client = clientRes.rows[0];

    const { invoiceType = 'monthly', existingInvoiceId } = args;

    if (existingInvoiceId) {
      const invoiceRes = await pool.query(
        "SELECT * FROM gt_invoices WHERE id = $1 AND client_id = $2 LIMIT 1",
        [existingInvoiceId, client.id]
      );

      if (invoiceRes.rows.length === 0) {
        throw new Error('Fatura específica não encontrada.');
      }

      const invoice = invoiceRes.rows[0];

      if (invoice.qr_code && invoice.qr_code_base64 && invoice.updated_at && (new Date() - new Date(invoice.updated_at) < 30 * 60 * 1000)) {
        return toConvex(invoice);
      } else {
        const description = (invoice.is_first_invoice || invoice.invoice_type === 'installation')
          ? 'Taxa de Instalação + 1ª Mensalidade - Sentinela GPS'
          : 'Mensalidade Sentinela GPS';

        const paymentData = await createPixPayment(parseFloat(invoice.amount), description, client.email, client.name, invoice.id);

        const updateRes = await pool.query(
          `UPDATE gt_invoices 
           SET payment_id = $1, qr_code = $2, qr_code_base64 = $3, mp_account_used = $4, updated_at = NOW()
           WHERE id = $5 RETURNING *`,
          [paymentData.paymentId, paymentData.qrCode, paymentData.qrCodeBase64, paymentData.mpAccountUsed, invoice.id]
        );

        return toConvex(updateRes.rows[0]);
      }
    } else {
      const isFirstInvoice = invoiceType === 'installation';

      const existingRes = await pool.query(
        "SELECT * FROM gt_invoices WHERE client_id = $1 AND status = 'pending' AND created_at > NOW() - INTERVAL '30 minutes' LIMIT 1",
        [client.id]
      );

      if (existingRes.rows.length > 0) {
        return toConvex(existingRes.rows[0]);
      } else {
        const amount = isFirstInvoice ? 90.00 : 40.00;
        const description = isFirstInvoice
          ? 'Taxa de Instalação + 1ª Mensalidade - Sentinela GPS'
          : 'Mensalidade Sentinela GPS';

        const dueDate = new Date(Date.now() + 5 * 24 * 60 * 60 * 1000);
        
        const newInvoiceId = crypto.randomUUID();
        const paymentData = await createPixPayment(amount, description, client.email, client.name, newInvoiceId);
        
        const insertRes = await pool.query(
          `INSERT INTO gt_invoices (
            id, client_id, amount, status, payment_method, payment_id, qr_code, qr_code_base64,
            mp_account_used, invoice_type, is_first_invoice, due_date, created_at, updated_at
          ) VALUES (
            $1, $2, $3, 'pending', 'pix', $4, $5, $6, $7, $8, $9, $10, NOW(), NOW()
          ) RETURNING *`,
          [
            newInvoiceId, client.id, amount,
            paymentData.paymentId, paymentData.qrCode, paymentData.qrCodeBase64, paymentData.mpAccountUsed,
            isFirstInvoice ? 'installation' : 'monthly',
            isFirstInvoice,
            dueDate
          ]
        );
        
        return toConvex(insertRes.rows[0]);
      }
    }
  },

  'gt_billing:markAsPaid': async (req, args) => {
    const { invoiceId } = args;
    if (!invoiceId) {
      throw new Error('ID da fatura é obrigatório');
    }

    const client = await pool.connect();
    try {
      await client.query('BEGIN');

      const invoiceRes = await client.query('SELECT * FROM gt_invoices WHERE id = $1 LIMIT 1', [invoiceId]);
      if (invoiceRes.rows.length === 0) {
        await client.query('ROLLBACK');
        throw new Error('Fatura não encontrada');
      }
      const invoice = invoiceRes.rows[0];

      if (invoice.status === 'paid') {
        await client.query('ROLLBACK');
        try {
          await syncPlatformAccessFromGtInvoice(invoice);
        } catch (planErr) {
          console.error('[Billing] Erro ao sincronizar plano já pago (markAsPaid):', planErr.message);
        }
        return true;
      }

      await client.query(
        `UPDATE gt_invoices 
         SET status = 'paid', paid_at = NOW(), updated_at = NOW() 
         WHERE id = $1`,
        [invoiceId]
      );

      const subRes = await client.query(
        `SELECT * FROM gt_subscriptions 
         WHERE client_id = $1 
         ORDER BY expires_at DESC LIMIT 1`,
        [invoice.client_id]
      );

      let subscriptionId;
      const now = new Date();

      if (subRes.rows.length > 0) {
        const currentSub = subRes.rows[0];
        let newExpiresAt;

        if (invoice.is_first_invoice || invoice.invoice_type === 'installation') {
          newExpiresAt = new Date(now.getTime() + 30 * 24 * 60 * 60 * 1000);
        } else if (currentSub.status === 'active' && new Date(currentSub.expires_at) > now) {
          newExpiresAt = new Date(new Date(currentSub.expires_at).getTime() + 30 * 24 * 60 * 60 * 1000);
        } else {
          newExpiresAt = new Date(now.getTime() + 30 * 24 * 60 * 60 * 1000);
        }

        await client.query(
          `UPDATE gt_subscriptions 
           SET status = 'active', expires_at = $1, updated_at = NOW() 
           WHERE id = $2`,
          [newExpiresAt, currentSub.id]
        );
        subscriptionId = currentSub.id;
      } else {
        const expiresAt = new Date(now.getTime() + 30 * 24 * 60 * 60 * 1000);
        const newSubRes = await client.query(
          `INSERT INTO gt_subscriptions (
            id, client_id, plan, status, price_monthly, starts_at, expires_at, created_at, updated_at
          ) VALUES (
            uuid_generate_v4(), $1, 'Premium', 'active', 40.00, $2, $3, NOW(), NOW()
          ) RETURNING id`,
          [invoice.client_id, now, expiresAt]
        );
        subscriptionId = newSubRes.rows[0].id;
      }

      await client.query(
        'UPDATE gt_invoices SET subscription_id = $1 WHERE id = $2',
        [subscriptionId, invoiceId]
      );

      await client.query(
        "UPDATE gt_clients SET status = 'active', updated_at = NOW() WHERE id = $1",
        [invoice.client_id]
      );

      await client.query('COMMIT');

      try {
        await syncPlatformAccessFromGtInvoice(invoice);
      } catch (planErr) {
        console.error('[Billing] Erro ao sincronizar plano Barber/Grill após markAsPaid:', planErr.message);
      }

      const notes = invoice.notes || '';
      if (!notes.startsWith('barberflow:') && !notes.startsWith('grillflow:')) {
        try {
          await generateNextMonthlyInvoice(invoice.client_id);
        } catch (genErr) {
          console.error('[Billing] Erro ao gerar próxima fatura mensal após markAsPaid:', genErr.message);
        }
      }

      return true;
    } catch (e) {
      await client.query('ROLLBACK');
      console.error('[Convex Emu] Erro ao marcar fatura como paga manualmente:', e.message);
      throw e;
    } finally {
      client.release();
    }
  },

  'gt_billing:createInvoice': async (req, args) => {
    const { clientId, amount, dueDate, invoiceType, notes, paid } = args || {};
    if (!clientId) throw new Error('ID do cliente é obrigatório.');
    const numAmount = Number(amount);
    if (!Number.isFinite(numAmount) || numAmount <= 0) throw new Error('Valor da fatura inválido.');
    const id = crypto.randomUUID();
    const type = ['installation', 'monthly', 'extra'].includes(invoiceType) ? invoiceType : 'monthly';
    const status = paid ? 'paid' : 'pending';
    const due = dueDate
      ? (/^\d{4}-\d{2}-\d{2}$/.test(String(dueDate).trim())
          ? new Date(`${String(dueDate).trim()}T12:00:00.000Z`)
          : new Date(dueDate))
      : new Date(Date.now() + 5 * 86400000);
    const res = await pool.query(
      `INSERT INTO gt_invoices (
         id, client_id, amount, status, payment_method, mp_account_used, invoice_type, is_first_invoice,
         due_date, notes, paid_at, created_at, updated_at
       ) VALUES ($1, $2, $3, $4, 'pix', 1, $5, $6, $7, $8, $9, NOW(), NOW())
       RETURNING *`,
      [id, clientId, numAmount, status, type, type === 'installation', due, notes || null, paid ? new Date() : null]
    );
    return toConvex(res.rows[0]);
  },

  'gt_billing:markAsUnpaid': async (req, args) => {
    const { invoiceId } = args || {};
    if (!invoiceId) throw new Error('ID da fatura é obrigatório');
    const res = await pool.query(
      `UPDATE gt_invoices
       SET status = 'pending', paid_at = NULL, updated_at = NOW()
       WHERE id = $1
       RETURNING *`,
      [invoiceId]
    );
    if (res.rows.length === 0) throw new Error('Fatura não encontrada');
    return toConvex(res.rows[0]);
  },

  'gt_billing:deleteInvoice': async (req, args) => {
    const { invoiceId } = args;
    if (!invoiceId) {
      throw new Error('ID da fatura é obrigatório');
    }

    try {
      await pool.query('DELETE FROM gt_invoices WHERE id = $1', [invoiceId]);
      return true;
    } catch (e) {
      console.error('[Convex Emu] Erro ao deletar fatura:', e.message);
      throw e;
    }
  }
};
