// ImobGrowth ERP — boleto e Pix pela conta Asaas da própria imobiliária, com baixa por webhook.
// O dinheiro nunca passa pelo FlowOS. Cobrança que ficou desatualizada é cancelada, não editada.

import { createCipheriv, createDecipheriv, randomBytes, timingSafeEqual } from 'node:crypto';
import { imobError } from '../core.js';
import { TODAY_SQL, erpContext, monthOf, withTx } from './access.js';
import { chargeTotal, fromCents, lateCharges, toCents } from './math.js';

const BASE_URLS = { prod: 'https://api.asaas.com/v3', sandbox: 'https://api-sandbox.asaas.com/v3' };
const KEY_PREFIXES = { $aact_prod_: 'prod', $aact_hmlg_: 'sandbox' };
const WEBHOOK_EVENTS = [
  'PAYMENT_CONFIRMED', 'PAYMENT_RECEIVED', 'PAYMENT_DELETED', 'PAYMENT_REFUNDED', 'PAYMENT_RECEIVED_IN_CASH_UNDONE',
];
const METHODS = { BOLETO: 'boleto', PIX: 'pix', CREDIT_CARD: 'card' };
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const BATCH_LIMIT = 100;

const CLEAR_SQL = `UPDATE ig_rent_charges SET gateway_id = NULL, gateway_url = NULL, gateway_total = NULL, gateway_due = NULL,
  gateway_paid = FALSE`;

const ITEMS_TOTAL_SQL = `(SELECT COALESCE(SUM(CASE WHEN i.kind = 'discount' THEN -i.amount ELSE i.amount END), 0)
  FROM ig_rent_charge_items i WHERE i.charge_id = h.id)`;

/** Chave de 32 bytes em base64 que cifra as chaves de API dos clientes. */
function cipherKey(env) {
  const key = Buffer.from(String(env.IMOB_GATEWAY_KEY || ''), 'base64');
  if (key.length !== 32) throw imobError('A cobrança por boleto e Pix ainda não foi configurada no servidor.', 503);
  return key;
}

export function sealKey(value, key) {
  const iv = randomBytes(12);
  const cipher = createCipheriv('aes-256-gcm', key, iv);
  const encrypted = Buffer.concat([cipher.update(value, 'utf8'), cipher.final()]);
  return [iv, cipher.getAuthTag(), encrypted].map((part) => part.toString('base64url')).join('.');
}

export function openKey(sealed, key) {
  const [iv, tag, bytes] = String(sealed).split('.').map((part) => Buffer.from(part, 'base64url'));
  const decipher = createDecipheriv('aes-256-gcm', key, iv);
  decipher.setAuthTag(tag);
  return Buffer.concat([decipher.update(bytes), decipher.final()]).toString('utf8');
}

export function environmentOf(apiKey) {
  return Object.entries(KEY_PREFIXES).find(([prefix]) => String(apiKey).startsWith(prefix))?.[1] ?? null;
}

function sameToken(given, expected) {
  const a = Buffer.from(String(given ?? ''));
  const b = Buffer.from(String(expected ?? ''));
  return b.length > 0 && a.length === b.length && timingSafeEqual(a, b);
}

/**
 * Corpo da cobrança no Asaas. Vencida vai para hoje já com multa e juros até aqui, porque o Asaas
 * calcula o atraso a partir do vencimento que ele recebe.
 */
export function buildPayment({ customer, charge, items, today }) {
  const total = chargeTotal(items);
  const overdue = charge.due_date < today;
  let value = total;
  if (overdue) {
    const late = lateCharges({
      total,
      rent: chargeTotal(items.filter((i) => i.kind === 'rent')),
      dueDate: charge.due_date,
      paidOn: today,
      finePercent: charge.late_fine_percent,
      interestMonthPercent: charge.interest_month_percent,
    });
    value += late.fine + late.interest;
  }
  const discount = overdue ? 0 : lateCharges({
    total,
    rent: chargeTotal(items.filter((i) => i.kind === 'rent')),
    dueDate: charge.due_date,
    paidOn: today,
    discountPercent: charge.early_discount_percent,
  }).discount;
  return {
    customer,
    billingType: 'UNDEFINED',
    value: fromCents(value),
    dueDate: overdue ? today : charge.due_date,
    description: `Aluguel ${charge.competence.slice(5)}/${charge.competence.slice(0, 4)} - ${charge.property_title}`.slice(0, 500),
    externalReference: charge.id,
    fine: { value: overdue ? 0 : Number(charge.late_fine_percent), type: 'PERCENTAGE' },
    interest: { value: Number(charge.interest_month_percent) },
    ...(discount > 0 ? { discount: { value: fromCents(discount), dueDateLimitDays: 0, type: 'FIXED' } } : {}),
  };
}

export function createImobGateway({ db, getImobTenant, ensureSchema, settleCharge, fetcher = fetch, env = process.env }) {
  const context = erpContext(db, getImobTenant);

  async function asaas(apiKey, method, path, body) {
    const environment = environmentOf(apiKey);
    if (!environment) throw imobError('Chave do Asaas inválida. Ela começa com $aact_prod_ ou $aact_hmlg_.');
    let res;
    try {
      res = await fetcher(`${BASE_URLS[environment]}${path}`, {
        method,
        headers: { access_token: apiKey, 'Content-Type': 'application/json', 'User-Agent': 'ImobGrowth' },
        body: body ? JSON.stringify(body) : undefined,
        signal: AbortSignal.timeout(15000),
      });
    } catch (err) {
      console.error('[ImobGrowth] Asaas fora do ar:', err.message);
      throw imobError('Não consegui falar com o Asaas. Tente de novo em instantes.', 502);
    }
    const data = await res.json().catch(() => ({}));
    if (res.ok) return data;
    if (res.status === 401) throw imobError('O Asaas recusou a chave de API. Conecte a conta de novo.', 409);
    const err = imobError(data?.errors?.[0]?.description || `O Asaas respondeu ${res.status}.`, res.status >= 500 ? 502 : 409);
    err.asaasStatus = res.status;
    throw err;
  }

  async function accountOf(tenantId) {
    const res = await db.query('SELECT * FROM ig_gateway_accounts WHERE tenant_id = $1', [tenantId]);
    return res.rows[0] ?? null;
  }

  async function requireAccount(tenantId) {
    const account = await accountOf(tenantId);
    if (!account) throw imobError('Conecte a conta Asaas para gerar boleto e Pix.', 409);
    return { ...account, apiKey: openKey(account.api_key_sealed, cipherKey(env)) };
  }

  async function managerContext(req, args) {
    const ctx = await context(req, args);
    if (!ctx.isManager) throw imobError('Só o gestor pode mudar esta configuração.', 403);
    return ctx;
  }

  async function status(req, args = {}) {
    const { tenant, isManager } = await context(req, args);
    const account = await accountOf(tenant.id);
    const reminders = await db.query('SELECT rent_email_reminders FROM ig_tenants WHERE id = $1', [tenant.id]);
    return {
      connected: Boolean(account),
      environment: account?.environment ?? null,
      emailReminders: reminders.rows[0]?.rent_email_reminders === true,
      canConfigure: isManager,
    };
  }

  async function connect(req, args = {}) {
    const { tenant, user } = await managerContext(req, args);
    const key = cipherKey(env);
    const apiKey = String(args.apiKey ?? '').trim();
    const environment = environmentOf(apiKey);
    if (!environment) throw imobError('Chave do Asaas inválida. Ela começa com $aact_prod_ ou $aact_hmlg_.');
    if (await accountOf(tenant.id)) throw imobError('Já existe uma conta conectada. Desconecte antes de trocar.', 409);

    const token = randomBytes(24).toString('hex');
    const api = String(env.IMOB_API_URL || 'https://api.fgaos.com.br').replace(/\/+$/, '');
    // Criar o webhook também confere a chave.
    const webhook = await asaas(apiKey, 'POST', '/webhooks', {
      name: 'ImobGrowth',
      url: `${api}/api/imobgrowth/public/asaas/${tenant.id}`,
      email: tenant.email || user.email,
      enabled: true,
      interrupted: false,
      apiVersion: 3,
      authToken: token,
      sendType: 'SEQUENTIALLY',
      events: WEBHOOK_EVENTS,
    });
    await db.query(
      `INSERT INTO ig_gateway_accounts (tenant_id, environment, api_key_sealed, webhook_token, webhook_id)
       VALUES ($1, $2, $3, $4, $5)`,
      [tenant.id, environment, sealKey(apiKey, key), token, webhook.id ?? null],
    );
    // Os clientes cadastrados no Asaas pertencem à conta anterior.
    await db.query('UPDATE ig_people SET gateway_customer_id = NULL WHERE tenant_id = $1', [tenant.id]);
    return { connected: true, environment };
  }

  /** Apaga no Asaas; cobrança que já não existe conta como apagada. */
  async function deletePayment(apiKey, id) {
    try {
      await asaas(apiKey, 'DELETE', `/payments/${encodeURIComponent(id)}`);
    } catch (err) {
      if (err.asaasStatus !== 404) throw err;
    }
  }

  async function disconnect(req, args = {}) {
    const { tenant } = await managerContext(req, args);
    const account = await requireAccount(tenant.id);
    const open = await db.query(
      "SELECT id, gateway_id FROM ig_rent_charges WHERE tenant_id = $1 AND gateway_id IS NOT NULL AND status <> 'paid'",
      [tenant.id],
    );
    let left = 0;
    for (const row of open.rows) {
      await deletePayment(account.apiKey, row.gateway_id).catch(() => { left += 1; });
    }
    if (account.webhook_id) {
      await asaas(account.apiKey, 'DELETE', `/webhooks/${encodeURIComponent(account.webhook_id)}`)
        .catch((err) => console.error('[ImobGrowth] apagar webhook do Asaas:', err.message));
    }
    await db.query(`${CLEAR_SQL} WHERE tenant_id = $1 AND status <> 'paid'`, [tenant.id]);
    await db.query('DELETE FROM ig_gateway_accounts WHERE tenant_id = $1', [tenant.id]);
    return { notCanceled: left };
  }

  async function setReminders(req, args = {}) {
    const { tenant } = await managerContext(req, args);
    await db.query('UPDATE ig_tenants SET rent_email_reminders = $2 WHERE id = $1', [tenant.id, args.enabled === true]);
    return true;
  }

  async function customerFor(account, person) {
    if (person.gateway_customer_id) return person.gateway_customer_id;
    if (!person.document) throw imobError(`Cadastre o CPF ou CNPJ de ${person.name} para gerar o boleto.`);
    const created = await asaas(account.apiKey, 'POST', '/customers', {
      name: person.name,
      cpfCnpj: person.document,
      email: person.email || undefined,
      externalReference: person.id,
      // Os avisos saem pela régua da imobiliária; os do Asaas seriam repetidos.
      notificationDisabled: true,
    });
    // Fora da transação: se a cobrança falhar, o cliente não é criado duas vezes.
    await db.query('UPDATE ig_people SET gateway_customer_id = $2 WHERE id = $1', [person.id, created.id]);
    return created.id;
  }

  async function createFor(tenantId, account, chargeId) {
    return withTx(db, async (q) => {
      // A trava impede dois boletos para a mesma parcela.
      const charge = (await q.query(
        `SELECT h.id, h.competence, h.status, h.gateway_id, h.gateway_url, to_char(h.due_date, 'YYYY-MM-DD') AS due_date,
                to_char(${TODAY_SQL}, 'YYYY-MM-DD') AS today, c.property_title, c.renter_id, c.late_fine_percent,
                c.interest_month_percent, c.early_discount_percent
           FROM ig_rent_charges h JOIN ig_rent_contracts c ON c.id = h.contract_id
          WHERE h.id = $1 AND h.tenant_id = $2 FOR UPDATE OF h`,
        [chargeId, tenantId],
      )).rows[0];
      if (!charge) throw imobError('Parcela não encontrada.', 404);
      if (charge.status !== 'open') throw imobError('Esta parcela não está em aberto.', 409);
      if (charge.gateway_id) return { url: charge.gateway_url };
      const items = (await q.query('SELECT kind, amount FROM ig_rent_charge_items WHERE charge_id = $1', [charge.id])).rows;
      const renter = (await q.query('SELECT * FROM ig_people WHERE id = $1 AND tenant_id = $2', [charge.renter_id, tenantId])).rows[0];
      const customer = await customerFor(account, renter);
      const payment = await asaas(account.apiKey, 'POST', '/payments', buildPayment({ customer, charge, items, today: charge.today }));
      const url = payment.invoiceUrl || payment.bankSlipUrl || null;
      await q.query(
        `UPDATE ig_rent_charges SET gateway_id = $3, gateway_url = $4, gateway_total = $5, gateway_due = $6, gateway_paid = FALSE
          WHERE id = $1 AND tenant_id = $2`,
        [charge.id, tenantId, payment.id, url, fromCents(chargeTotal(items)), charge.due_date],
      );
      return { url };
    });
  }

  async function createCharge(req, args = {}) {
    const { tenant } = await context(req, args);
    return createFor(tenant.id, await requireAccount(tenant.id), args.id);
  }

  /** Boleto para todas as parcelas em aberto que vencem no mês e ainda não têm um. */
  async function createMonth(req, args = {}) {
    const { tenant } = await context(req, args);
    const month = monthOf(args.month);
    const account = await requireAccount(tenant.id);
    const rows = (await db.query(
      `SELECT h.id, r.name AS renter_name FROM ig_rent_charges h
         JOIN ig_rent_contracts c ON c.id = h.contract_id JOIN ig_people r ON r.id = c.renter_id
        WHERE h.tenant_id = $1 AND h.status = 'open' AND h.gateway_id IS NULL AND to_char(h.due_date, 'YYYY-MM') = $2
        ORDER BY h.due_date, r.name LIMIT ${BATCH_LIMIT}`,
      [tenant.id, month],
    )).rows;
    const failed = [];
    let created = 0;
    for (const row of rows) {
      try {
        await createFor(tenant.id, account, row.id);
        created += 1;
      } catch (err) {
        failed.push({ renterName: row.renter_name, message: err.statusCode ? err.message : 'Erro ao gerar.' });
        if (!err.statusCode) console.error('[ImobGrowth] boleto do mês:', err.message);
      }
    }
    return { created, failed };
  }

  /**
   * Cancela no Asaas o que não bate mais com a parcela: baixada à mão, cancelada, com outro valor ou
   * vencimento. Roda depois das ações que mexem em parcelas.
   */
  async function sweep(tenantId) {
    const rows = (await db.query(
      `SELECT h.id, h.status, h.gateway_id, h.gateway_paid,
              (h.gateway_total IS DISTINCT FROM ${ITEMS_TOTAL_SQL} OR h.gateway_due IS DISTINCT FROM h.due_date) AS changed
         FROM ig_rent_charges h
        WHERE h.tenant_id = $1 AND h.gateway_id IS NOT NULL AND NOT (h.gateway_paid AND h.status = 'paid')`,
      [tenantId],
    )).rows;
    // Paga pelo boleto e depois estornada: o dinheiro já entrou, só solta o vínculo.
    const reopened = rows.filter((r) => r.gateway_paid);
    const stale = rows.filter((r) => !r.gateway_paid && (r.status !== 'open' || r.changed));
    if (!reopened.length && !stale.length) return;
    for (const row of reopened) await db.query(`${CLEAR_SQL} WHERE id = $1 AND tenant_id = $2`, [row.id, tenantId]);
    if (!stale.length) return;
    const account = await requireAccount(tenantId);
    for (const row of stale) {
      try {
        await deletePayment(account.apiKey, row.gateway_id);
        await db.query(`${CLEAR_SQL} WHERE id = $1 AND tenant_id = $2 AND gateway_id = $3`, [row.id, tenantId, row.gateway_id]);
      } catch (err) {
        console.error('[ImobGrowth] cancelar boleto:', err.message);
      }
    }
  }

  /** Envolve uma ação do ERP: depois dela, cancela os boletos que ficaram desatualizados. */
  const thenSweep = (handler) => async (req, args = {}) => {
    const result = await handler(req, args);
    try {
      const { tenant } = await getImobTenant(req, args);
      await sweep(tenant.id);
    } catch (err) {
      console.error('[ImobGrowth] conferir boletos:', err.message);
    }
    return result;
  };

  /** Excluir o contrato apaga as parcelas, então os boletos são lidos antes. */
  const deletingContract = (handler) => async (req, args = {}) => {
    const { tenant } = await context(req, args);
    const rows = (await db.query(
      'SELECT gateway_id FROM ig_rent_charges WHERE contract_id = $1 AND tenant_id = $2 AND gateway_id IS NOT NULL',
      [args.id, tenant.id],
    )).rows;
    const result = await handler(req, args);
    if (rows.length) {
      try {
        const account = await requireAccount(tenant.id);
        for (const row of rows) await deletePayment(account.apiKey, row.gateway_id);
      } catch (err) {
        console.error('[ImobGrowth] cancelar boletos do contrato excluído:', err.message);
      }
    }
    return result;
  };

  async function note(q, tenantId, chargeId, message) {
    await q.query(
      "INSERT INTO ig_rent_contacts (tenant_id, charge_id, note, created_by) VALUES ($1, $2, $3, 'Asaas')",
      [tenantId, chargeId, message],
    );
  }

  /** Aviso do Asaas. Entrega é "ao menos uma vez": repetir o mesmo evento não muda nada. */
  async function webhook(tenantId, token, body = {}) {
    await ensureSchema();
    const account = UUID.test(String(tenantId)) ? await accountOf(tenantId) : null;
    if (!account || !sameToken(token, account.webhook_token)) throw imobError('Não autorizado.', 401);
    const { event, payment } = body;
    if (!payment?.id || !WEBHOOK_EVENTS.includes(event)) return { ok: true };

    await withTx(db, async (q) => {
      const charge = (await q.query(
        'SELECT * FROM ig_rent_charges WHERE tenant_id = $1 AND gateway_id = $2 FOR UPDATE',
        [tenantId, String(payment.id)],
      )).rows[0];
      if (!charge) return;

      if (event === 'PAYMENT_DELETED') {
        if (charge.status === 'open') await q.query(`${CLEAR_SQL} WHERE id = $1 AND tenant_id = $2`, [charge.id, tenantId]);
        return;
      }
      if (event === 'PAYMENT_REFUNDED' || event === 'PAYMENT_RECEIVED_IN_CASH_UNDONE') {
        await note(q, tenantId, charge.id, 'O Asaas desfez este pagamento. Confira e estorne a baixa se for o caso.');
        return;
      }
      if (charge.gateway_paid) return;
      await q.query('UPDATE ig_rent_charges SET gateway_paid = TRUE WHERE id = $1 AND tenant_id = $2', [charge.id, tenantId]);
      if (charge.status !== 'open') {
        await note(q, tenantId, charge.id, 'Pagamento recebido no Asaas para uma parcela já baixada. Confira se não houve cobrança em dobro.');
        return;
      }
      const today = (await q.query(`SELECT to_char(${TODAY_SQL}, 'YYYY-MM-DD') AS today`)).rows[0]?.today;
      await settleCharge(q, tenantId, charge, {
        paidOn: String(payment.clientPaymentDate || payment.paymentDate || today).slice(0, 10),
        method: METHODS[payment.billingType] ?? 'other',
        received: toCents(payment.value),
      });
    });
    return { ok: true };
  }

  return {
    queries: { 'imob:erpGateway': status },
    mutations: {
      'imob:erpConnectGateway': connect,
      'imob:erpDisconnectGateway': disconnect,
      'imob:erpSetRentReminders': setReminders,
      'imob:erpCreateGatewayCharge': createCharge,
      'imob:erpCreateGatewayMonth': createMonth,
    },
    thenSweep,
    deletingContract,
    webhook,
  };
}
