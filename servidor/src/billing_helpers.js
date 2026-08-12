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
