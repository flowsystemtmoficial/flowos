// ImobGrowth — cobrança mensal por PIX do corretor (Mercado Pago).
// Faturas ficam em ig_invoices, isoladas de gt_invoices (Sentinela/Grill/Barber).
// Funções puras + acesso ao banco por injeção, para testar sem Mercado Pago real.

import { imobError } from './core.js';

export const IMOB_BILLING_SQL = `
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS trial_ends_at DATE;
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS source_lead_id UUID;
CREATE UNIQUE INDEX IF NOT EXISTS uq_ig_tenants_source_lead ON ig_tenants(source_lead_id) WHERE source_lead_id IS NOT NULL;

CREATE TABLE IF NOT EXISTS ig_invoices (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id UUID NOT NULL REFERENCES ig_tenants(id) ON DELETE CASCADE,
  reference_month CHAR(7) NOT NULL,
  amount NUMERIC(12,2) NOT NULL,
  due_date DATE NOT NULL,
  status VARCHAR(12) NOT NULL DEFAULT 'pending',
  payment_id TEXT,
  old_payment_ids TEXT[] NOT NULL DEFAULT '{}',
  pix_code TEXT,
  pix_qr_base64 TEXT,
  pix_created_at TIMESTAMPTZ,
  mp_account SMALLINT,
  paid_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE (tenant_id, reference_month)
);
CREATE INDEX IF NOT EXISTS idx_ig_invoices_payment ON ig_invoices(payment_id);
`;

/** Quantos dias antes do vencimento o corretor já pode pagar. */
export const PAY_AHEAD_DAYS = 10;
/** PIX mais velho que isso é regenerado (o do Mercado Pago expira em 24 h). */
export const PIX_MAX_AGE_HOURS = 12;

/** DATE do pg (Date local) ou 'YYYY-MM-DD' → 'YYYY-MM-DD'. */
export function ymd(v) {
  if (!v) return null;
  if (typeof v === 'string') return v.slice(0, 10);
  const d = new Date(v);
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
}

const parts = (s) => s.split('-').map(Number);
const daysIn = (y, m) => new Date(y, m, 0).getDate();
const pad = (n) => String(n).padStart(2, '0');

/**
 * Próxima cobrança do corretor.
 * - Sem pagamento anterior e com teste grátis: vence no fim do teste.
 * - Sem pagamento anterior e sem teste: vence hoje.
 * - Com pagamento: mês seguinte ao último pago, no dia de vencimento (billing_day, senão o dia do 1º vencimento).
 * [lastPaidRef] é 'YYYY-MM' do último mês pago. [today] é 'YYYY-MM-DD'.
 */
export function nextCharge({ billingDay, trialEndsAt, lastPaidRef, today }) {
  const trial = ymd(trialEndsAt);
  let ref;
  let due;
  if (!lastPaidRef) {
    due = trial && trial > today ? trial : today;
    ref = due.slice(0, 7);
  } else {
    const [y, m] = parts(lastPaidRef);
    const ny = m === 12 ? y + 1 : y;
    const nm = m === 12 ? 1 : m + 1;
    const day = Math.min(billingDay || parts(trial || today)[2], daysIn(ny, nm));
    ref = `${ny}-${pad(nm)}`;
    due = `${ref}-${pad(day)}`;
  }
  const limit = new Date(`${today}T00:00:00`);
  limit.setDate(limit.getDate() + PAY_AHEAD_DAYS);
  const payable = due <= ymd(limit);
  return { referenceMonth: ref, dueDate: due, payable };
}

const todayYmd = (now = new Date()) => ymd(now);

/**
 * Devolve a fatura PIX em aberto do corretor, criando fatura e PIX quando necessário.
 * [createPix] = ({ amount, description, email, name, invoiceId }) → { paymentId, qrCode, qrCodeBase64, mpAccountUsed }.
 * Com [getPayment], confere antes no Mercado Pago as faturas pendentes (reserva para webhook perdido).
 */
export async function getOrCreatePix({ db, tenant, createPix, getPayment = null, now = new Date() }) {
  if (!createPix) throw imobError('Cobrança por PIX indisponível no momento.', 503);
  const amount = Number(tenant.monthly_fee || 0);
  if (!(amount > 0)) throw imobError('Seu plano ainda não tem valor definido. Fale com o suporte.', 409);
  if (!tenant.email) throw imobError('Cadastre um e-mail no perfil para gerar o PIX.', 409);

  if (getPayment) await reconcilePending({ db, tenantId: tenant.id, getPayment });

  const last = await db.query(
    `SELECT reference_month FROM ig_invoices WHERE tenant_id = $1 AND status = 'paid'
      ORDER BY reference_month DESC LIMIT 1`,
    [tenant.id],
  );
  const charge = nextCharge({
    billingDay: tenant.billing_day,
    trialEndsAt: tenant.trial_ends_at,
    lastPaidRef: last.rows[0]?.reference_month ?? null,
    today: todayYmd(now),
  });
  if (!charge.payable) return { payable: false, dueDate: charge.dueDate, referenceMonth: charge.referenceMonth };

  const upsert = await db.query(
    `INSERT INTO ig_invoices (tenant_id, reference_month, amount, due_date)
     VALUES ($1, $2, $3, $4)
     ON CONFLICT (tenant_id, reference_month) DO UPDATE SET reference_month = EXCLUDED.reference_month
     RETURNING *`,
    [tenant.id, charge.referenceMonth, amount, charge.dueDate],
  );
  const inv = upsert.rows[0];
  if (inv.status === 'paid') return { payable: false, dueDate: charge.dueDate, referenceMonth: charge.referenceMonth };

  const fresh =
    inv.pix_code &&
    inv.pix_created_at &&
    now.getTime() - new Date(inv.pix_created_at).getTime() < PIX_MAX_AGE_HOURS * 3600 * 1000;
  if (fresh) return { payable: true, invoice: inv };

  const pix = await createPix({
    amount: Number(inv.amount),
    description: `ImobGrowth ${inv.reference_month}`,
    email: tenant.email,
    name: tenant.owner_name || tenant.name,
    invoiceId: inv.id,
  });
  const saved = await db.query(
    `UPDATE ig_invoices
        SET payment_id = $2, pix_code = $3, pix_qr_base64 = $4, pix_created_at = NOW(), mp_account = $5,
            old_payment_ids = CASE WHEN payment_id IS NULL THEN old_payment_ids ELSE array_append(old_payment_ids, payment_id) END
      WHERE id = $1 RETURNING *`,
    [inv.id, pix.paymentId, pix.qrCode, pix.qrCodeBase64, pix.mpAccountUsed ?? null],
  );
  return { payable: true, invoice: saved.rows[0] };
}

/** Baixa as faturas pendentes já pagas. Falha na consulta só vai para o log. */
async function reconcilePending({ db, tenantId, getPayment }) {
  const res = await db.query(
    `SELECT payment_id FROM ig_invoices WHERE tenant_id = $1 AND status = 'pending' AND payment_id IS NOT NULL`,
    [tenantId],
  );
  for (const { payment_id: paymentId } of res.rows) {
    try {
      await settleImobPayment({ db, paymentId, getPayment });
    } catch (err) {
      console.error(`[ImobGrowth] conferência do pagamento ${paymentId}:`, err.message);
    }
  }
}

/**
 * Baixa de pagamento vindo do webhook do Mercado Pago.
 * Retorna { handled:false } quando o pagamento não é do ImobGrowth (o webhook segue o fluxo normal).
 * [getPayment] = (paymentId, mpAccount) → { payment } (mesma forma de getPaymentDetails).
 */
export async function settleImobPayment({ db, paymentId, getPayment }) {
  const id = String(paymentId);
  let inv;
  try {
    const res = await db.query(
      'SELECT * FROM ig_invoices WHERE payment_id = $1 OR $1 = ANY(old_payment_ids) LIMIT 1',
      [id],
    );
    inv = res.rows[0];
  } catch (err) {
    // Tabela ausente ou banco fora: não pode quebrar o webhook dos outros produtos.
    console.error('[ImobGrowth] busca de fatura no webhook:', err.message);
    return { handled: false };
  }
  if (!inv) return { handled: false };
  if (inv.status === 'paid') return { handled: true, status: 'paid' };

  const details = await getPayment(id, inv.mp_account ?? undefined);
  const payment = details?.payment;
  if (!payment) throw new Error('Não foi possível recuperar o pagamento no Mercado Pago.');
  if (payment.status !== 'approved') return { handled: true, status: payment.status };

  // Defesa: valor aprovado precisa cobrir a fatura (ids fake_ só existem em teste).
  if (!id.startsWith('fake_') && Number(payment.transaction_amount) < Number(inv.amount)) {
    console.error(`[ImobGrowth] pagamento ${id} com valor menor que a fatura ${inv.id}`);
    return { handled: true, status: 'amount_mismatch' };
  }

  const upd = await db.query(
    `UPDATE ig_invoices SET status = 'paid', paid_at = NOW() WHERE id = $1 AND status <> 'paid' RETURNING tenant_id`,
    [inv.id],
  );
  if (upd.rows[0]) {
    await db.query(
      `UPDATE ig_tenants
          SET payment_status = CASE WHEN payment_status = 'cortesia' THEN payment_status ELSE 'em_dia' END,
              started_at = COALESCE(started_at, CURRENT_DATE), updated_at = NOW()
        WHERE id = $1`,
      [upd.rows[0].tenant_id],
    );
  }
  return { handled: true, status: 'paid' };
}
