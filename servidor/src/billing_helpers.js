// ============================================================
// billing_helpers.js — Geração automática de faturas Sentinela GPS
// Módulo isolado para evitar dependência circular entre
// convex_emu.js e mercadopago.js
// ============================================================
import { pool } from './db.js';

/**
 * Gera a fatura de instalação para um novo cliente.
 * R$90 = R$50 (taxa de instalação) + R$40 (1ª mensalidade)
 * Registra como 'pending' SEM PIX — gerado quando o usuário clicar em pagar.
 * Due date: 5 dias a partir de agora para dar prazo inicial.
 */
export async function generateFirstInstallationInvoice(clientId) {
  // Verifica se já existe alguma fatura para este cliente (não duplicar)
  const existingRes = await pool.query(
    'SELECT id FROM gt_invoices WHERE client_id = $1 LIMIT 1',
    [clientId]
  );
  if (existingRes.rows.length > 0) {
    console.log(`[Billing] Cliente ${clientId} já possui faturas. Pulando geração de instalação.`);
    return;
  }

  const dueDate = new Date(Date.now() + 5 * 24 * 60 * 60 * 1000); // 5 dias para pagar
  await pool.query(
    `INSERT INTO gt_invoices (
      id, client_id, amount, status, payment_method,
      invoice_type, is_first_invoice, due_date, created_at, updated_at
    ) VALUES (
      uuid_generate_v4(), $1, 90.00, 'pending', 'pix',
      'installation', TRUE, $2, NOW(), NOW()
    )`,
    [clientId, dueDate]
  );
  console.log(`[Billing] Fatura de instalação R$90 criada para cliente ${clientId}. Vencimento: ${dueDate.toISOString()}`);
}

/**
 * Gera a próxima fatura mensal para um cliente após pagamento.
 * Registra como 'pending' SEM PIX — gerado na hora que o usuário clica em pagar.
 * Due date: 30 dias a partir de hoje (data de renovação).
 */
export async function generateNextMonthlyInvoice(clientId) {
  // Verifica se já existe fatura mensal pendente no futuro para não duplicar
  const existingRes = await pool.query(
    `SELECT id FROM gt_invoices
     WHERE client_id = $1 AND status = 'pending' AND invoice_type = 'monthly'
     AND due_date > NOW()
     LIMIT 1`,
    [clientId]
  );
  if (existingRes.rows.length > 0) {
    console.log(`[Billing] Cliente ${clientId} já possui mensalidade pendente futura. Pulando geração.`);
    return;
  }

  const dueDate = new Date(Date.now() + 30 * 24 * 60 * 60 * 1000); // 30 dias
  await pool.query(
    `INSERT INTO gt_invoices (
      id, client_id, amount, status, payment_method,
      invoice_type, is_first_invoice, due_date, created_at, updated_at
    ) VALUES (
      uuid_generate_v4(), $1, 40.00, 'pending', 'pix',
      'monthly', FALSE, $2, NOW(), NOW()
    )`,
    [clientId, dueDate]
  );
  console.log(`[Billing] Próxima mensalidade R$40 gerada para cliente ${clientId}. Vencimento: ${dueDate.toISOString()}`);
}

/**
 * Sincroniza acesso BarberFlow/GrillFlow em auth_users a partir de uma gt_invoice paga.
 * Idempotente: usa GREATEST com expires_at da gt_subscriptions (não empilha +30d a cada chamada).
 */
export async function syncPlatformAccessFromGtInvoice(invoice) {
  const notes = invoice?.notes || '';
  if (!notes.startsWith('barberflow:') && !notes.startsWith('grillflow:')) {
    return { synced: false };
  }

  const clientId = invoice.client_id;
  const emailRes = await pool.query(
    'SELECT email FROM gt_clients WHERE id = $1 LIMIT 1',
    [clientId]
  );
  if (emailRes.rows.length === 0) {
    throw new Error(`gt_client ${clientId} sem e-mail para sincronizar plano`);
  }
  const clientEmail = emailRes.rows[0].email;

  const subRes = await pool.query(
    `SELECT expires_at FROM gt_subscriptions
     WHERE client_id = $1
     ORDER BY expires_at DESC NULLS LAST
     LIMIT 1`,
    [clientId]
  );
  const fallbackUntil = new Date(Date.now() + 30 * 24 * 60 * 60 * 1000);
  const subExpires = subRes.rows[0]?.expires_at ? new Date(subRes.rows[0].expires_at) : null;
  const paidUntil = subExpires && subExpires > fallbackUntil ? subExpires : fallbackUntil;

  if (notes.startsWith('grillflow:')) {
    const plan = notes.replace('grillflow:', '');
    const planEnum = plan === 'basic' ? 'GrillOsPlan.pdvOnly' : 'GrillOsPlan.allAccess';
    const upd = await pool.query(
      `UPDATE auth_users
       SET grill_os_plan = $1,
           grill_os_paid_until = GREATEST(
             COALESCE(grill_os_paid_until, $2::timestamptz),
             $2::timestamptz
           )
       WHERE lower(email) = lower($3)
       RETURNING email, grill_os_paid_until`,
      [planEnum, paidUntil, clientEmail]
    );
    if (upd.rows.length === 0) {
      console.warn(`[Billing] auth_users não encontrado para GrillFlow: ${clientEmail}`);
      return { synced: false, product: 'grillflow', email: clientEmail };
    }
    console.log(`[Billing] GrillFlow liberado para ${clientEmail} até ${upd.rows[0].grill_os_paid_until?.toISOString?.() || paidUntil.toISOString()}`);
    return { synced: true, product: 'grillflow', email: clientEmail, paidUntil };
  }

  const plan = notes.replace('barberflow:', '');
  const planEnum = plan === 'basic' ? 'AgendaOsPlan.appointmentsOnly' : 'AgendaOsPlan.allAccess';
  const upd = await pool.query(
    `UPDATE auth_users
     SET agenda_os_plan = $1,
         agenda_os_paid_until = GREATEST(
           COALESCE(agenda_os_paid_until, $2::timestamptz),
           $2::timestamptz
         )
     WHERE lower(email) = lower($3)
     RETURNING email, agenda_os_paid_until`,
    [planEnum, paidUntil, clientEmail]
  );
  if (upd.rows.length === 0) {
    console.warn(`[Billing] auth_users não encontrado para BarberFlow: ${clientEmail}`);
    return { synced: false, product: 'barberflow', email: clientEmail };
  }
  console.log(`[Billing] BarberFlow liberado para ${clientEmail} até ${upd.rows[0].agenda_os_paid_until?.toISOString?.() || paidUntil.toISOString()}`);
  return { synced: true, product: 'barberflow', email: clientEmail, paidUntil };
}
