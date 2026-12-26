// ImobGrowth — indique e ganhe.
// Cliente que indica ganha 1 mês grátis (fatura de R$ 0 já quitada); parceiro recebe R$ 30, pagos por fora.
// O prêmio vale 30 dias depois do 1º pagamento do indicado, uma vez por indicado.

import { imobError, slugify } from './core.js';
import { nextCharge, ymd } from './billing.js';
import { withTx } from './erp/access.js';

export const PARTNER_REWARD = 30;
export const REWARD_AFTER_DAYS = 30;

export const IMOB_REFERRALS_SQL = `
CREATE TABLE IF NOT EXISTS ig_referral_partners (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  code VARCHAR(80) UNIQUE NOT NULL,
  name VARCHAR(160) NOT NULL,
  whatsapp VARCHAR(40),
  created_at TIMESTAMPTZ DEFAULT NOW()
);
CREATE TABLE IF NOT EXISTS ig_referrals (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  referrer_tenant_id UUID REFERENCES ig_tenants(id) ON DELETE CASCADE,
  partner_id UUID REFERENCES ig_referral_partners(id) ON DELETE CASCADE,
  lead_id UUID UNIQUE,
  tenant_id UUID UNIQUE REFERENCES ig_tenants(id) ON DELETE SET NULL,
  name VARCHAR(160),
  whatsapp VARCHAR(40),
  rewarded_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  CHECK ((referrer_tenant_id IS NULL) <> (partner_id IS NULL))
);
`;

/** Últimos 11 dígitos (DDD + número), para comparar com ou sem o 55; nulo se curto demais. */
export function phoneKey(value) {
  const digits = String(value ?? '').replace(/\D/g, '');
  return digits.length >= 10 ? digits.slice(-11) : null;
}
const PHONE_SQL = (col) => `RIGHT(regexp_replace(COALESCE(${col}, ''), '\\D', '', 'g'), 11)`;

/** Data do 1º pagamento de verdade (o mês grátis não conta). */
const FIRST_PAID_SQL = `(SELECT MIN(i.paid_at) FROM ig_invoices i
   WHERE i.tenant_id = t.id AND i.status = 'paid' AND i.amount > 0)`;

/**
 * Lead vindo de um link de indicação. Código desconhecido, número que já é cliente
 * ou já indicado por outra pessoa não geram indicação. Devolve o nome de quem indicou.
 */
export async function recordReferralLead({ db, code, leadId, name, whatsapp }) {
  const ref = String(code ?? '').trim().toLowerCase().slice(0, 80);
  const key = phoneKey(whatsapp);
  if (!ref || !leadId || !key) return null;

  const isPartner = ref.startsWith('p.');
  const found = await db.query(
    isPartner
      ? 'SELECT id, name FROM ig_referral_partners WHERE code = $1'
      : "SELECT id, name FROM ig_tenants WHERE slug = $1 AND status = 'active'",
    [ref],
  );
  const referrer = found.rows[0];
  if (!referrer) return null;

  const taken = await db.query(
    `SELECT 1 FROM ig_tenants WHERE ${PHONE_SQL('whatsapp')} = $1
     UNION ALL SELECT 1 FROM ig_referrals WHERE ${PHONE_SQL('whatsapp')} = $1 LIMIT 1`,
    [key],
  );
  if (taken.rows.length) return null;

  await db.query(
    `INSERT INTO ig_referrals (referrer_tenant_id, partner_id, lead_id, name, whatsapp)
     VALUES ($1, $2, $3, $4, $5) ON CONFLICT (lead_id) DO NOTHING`,
    [isPartner ? null : referrer.id, isPartner ? referrer.id : null, leadId, name, whatsapp],
  );
  return referrer.name;
}

/** Liga o cliente recém-criado à indicação, pelo lead de origem ou pelo WhatsApp. */
export async function linkReferralTenant({ db, tenant, leadId = null }) {
  if (!tenant?.id) return;
  await db.query(
    `UPDATE ig_referrals SET tenant_id = $1
      WHERE id = (SELECT id FROM ig_referrals
                   WHERE tenant_id IS NULL AND (lead_id = $2 OR ${PHONE_SQL('whatsapp')} = $3)
                   ORDER BY created_at LIMIT 1)
        AND NOT EXISTS (SELECT 1 FROM ig_referrals WHERE tenant_id = $1)`,
    [tenant.id, leadId, phoneKey(tenant.whatsapp)],
  );
}

/** Dá o mês grátis de uma indicação. Falso quando ainda não dá ou já foi dado. */
async function giveFreeMonth(db, referralId, now) {
  return withTx(db, async (tx) => {
    const locked = await tx.query(
      'SELECT referrer_tenant_id FROM ig_referrals WHERE id = $1 AND rewarded_at IS NULL FOR UPDATE',
      [referralId],
    );
    if (!locked.rows[0]) return false;
    // Trava o cliente: duas indicações dele não podem cair no mesmo mês.
    const tenant = (await tx.query('SELECT * FROM ig_tenants WHERE id = $1 FOR UPDATE', [locked.rows[0].referrer_tenant_id])).rows[0];
    const last = await tx.query(
      "SELECT reference_month FROM ig_invoices WHERE tenant_id = $1 AND status = 'paid' ORDER BY reference_month DESC LIMIT 1",
      [tenant.id],
    );
    const charge = nextCharge({
      billingDay: tenant.billing_day,
      trialEndsAt: tenant.trial_ends_at,
      lastPaidRef: last.rows[0]?.reference_month ?? null,
      today: ymd(now),
    });
    // PIX gerado há menos de 24 h ainda pode ser pago: espera a próxima rodada.
    const open = await tx.query(
      `SELECT 1 FROM ig_invoices WHERE tenant_id = $1 AND reference_month = $2
          AND pix_created_at > NOW() - INTERVAL '24 hours'`,
      [tenant.id, charge.referenceMonth],
    );
    if (open.rows.length) return false;

    await tx.query(
      `INSERT INTO ig_invoices (tenant_id, reference_month, amount, due_date, status, paid_at)
       VALUES ($1, $2, 0, $3, 'paid', NOW())
       ON CONFLICT (tenant_id, reference_month) DO UPDATE
         SET amount = 0, status = 'paid', paid_at = NOW(), pix_code = NULL, pix_qr_base64 = NULL`,
      [tenant.id, charge.referenceMonth, charge.dueDate],
    );
    await tx.query(
      "UPDATE ig_tenants SET payment_status = 'em_dia', updated_at = NOW() WHERE id = $1 AND payment_status = 'atrasado' AND $2::date <= CURRENT_DATE",
      [tenant.id, charge.dueDate],
    );
    await tx.query('UPDATE ig_referrals SET rewarded_at = NOW() WHERE id = $1', [referralId]);
    return true;
  });
}

/**
 * Job: libera os meses grátis vencidos. Cliente em cortesia ou sem mensalidade fica
 * pendente e recebe quando passar a pagar.
 */
export async function runImobReferralRewards({ db, now = new Date() }) {
  const due = await db.query(
    `SELECT r.id FROM ig_referrals r
       JOIN ig_tenants t ON t.id = r.tenant_id
       JOIN ig_tenants o ON o.id = r.referrer_tenant_id
      WHERE r.rewarded_at IS NULL
        AND t.status = 'active' AND t.canceled_at IS NULL
        AND o.status = 'active' AND o.canceled_at IS NULL
        AND o.payment_status <> 'cortesia' AND o.monthly_fee > 0
        AND o.id <> t.id
        AND (o.email IS NULL OR LOWER(o.email) IS DISTINCT FROM LOWER(t.email))
        AND (${PHONE_SQL('o.whatsapp')} = '' OR ${PHONE_SQL('o.whatsapp')} <> ${PHONE_SQL('t.whatsapp')})
        AND ${FIRST_PAID_SQL} <= $1::timestamptz - INTERVAL '${REWARD_AFTER_DAYS} days'
      ORDER BY r.created_at`,
    [now],
  );
  let rewarded = 0;
  for (const row of due.rows) {
    if (await giveFreeMonth(db, row.id, now)) rewarded += 1;
  }
  return { rewarded };
}

const STATUS_SQL = `CASE
  WHEN r.rewarded_at IS NOT NULL THEN 'premiada'
  WHEN t.id IS NULL THEN 'contato'
  WHEN t.status <> 'active' OR t.canceled_at IS NOT NULL THEN 'cancelada'
  WHEN ${FIRST_PAID_SQL} IS NULL THEN 'teste'
  WHEN ${FIRST_PAID_SQL} <= NOW() - INTERVAL '${REWARD_AFTER_DAYS} days' THEN 'liberada'
  ELSE 'pagando' END`;

export function createImobReferrals({ db, getImobTenant, requireManager, requireAdmin, toClient }) {
  /** O gestor vê o próprio código e, de cada indicado, só o primeiro nome e a situação. */
  async function getMyReferrals(req, args) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const res = await db.query(
      `SELECT split_part(COALESCE(t.owner_name, r.name, t.name, ''), ' ', 1) AS name, ${STATUS_SQL} AS status
         FROM ig_referrals r LEFT JOIN ig_tenants t ON t.id = r.tenant_id
        WHERE r.referrer_tenant_id = $1 ORDER BY r.created_at DESC LIMIT 50`,
      [ctx.tenant.id],
    );
    return { code: ctx.tenant.slug, items: res.rows.map(toClient) };
  }

  async function adminListReferrals(req) {
    await requireAdmin(req);
    const [items, partners] = await Promise.all([
      db.query(
        `SELECT r.id, r.tenant_id, r.created_at, r.rewarded_at, COALESCE(t.name, r.name) AS name, r.whatsapp,
                o.name AS referrer_name, p.name AS partner_name, p.whatsapp AS partner_whatsapp, ${STATUS_SQL} AS status
           FROM ig_referrals r
           LEFT JOIN ig_tenants t ON t.id = r.tenant_id
           LEFT JOIN ig_tenants o ON o.id = r.referrer_tenant_id
           LEFT JOIN ig_referral_partners p ON p.id = r.partner_id
          ORDER BY r.created_at DESC LIMIT 200`,
      ),
      db.query('SELECT id, code, name, whatsapp FROM ig_referral_partners ORDER BY name'),
    ]);
    return { items: items.rows.map(toClient), partners: partners.rows.map(toClient), partnerReward: PARTNER_REWARD };
  }

  async function adminSaveReferralPartner(req, args = {}) {
    await requireAdmin(req);
    const name = String(args.name ?? '').trim().slice(0, 160);
    if (!name) throw imobError('Informe o nome do parceiro.');
    const code = `p.${slugify(name).slice(0, 40) || 'parceiro'}-${Math.random().toString(36).slice(2, 6)}`;
    const res = await db.query(
      'INSERT INTO ig_referral_partners (code, name, whatsapp) VALUES ($1, $2, $3) RETURNING id, code, name, whatsapp',
      [code, name, String(args.whatsapp ?? '').trim().slice(0, 40) || null],
    );
    return toClient(res.rows[0]);
  }

  /** `{ id, paid: true }` marca o parceiro como pago; senão vincula um cliente a quem o indicou. */
  async function adminSetReferral(req, args = {}) {
    await requireAdmin(req);
    if (args.paid === true) {
      if (!args.id) throw imobError('id é obrigatório.');
      const paid = await db.query(
        'UPDATE ig_referrals SET rewarded_at = NOW() WHERE id = $1 AND partner_id IS NOT NULL AND rewarded_at IS NULL RETURNING id',
        [args.id],
      );
      if (!paid.rows[0]) throw imobError('Indicação não encontrada ou já paga.', 404);
      return { ok: true };
    }
    const { tenantId, referrerTenantId = null, partnerId = null } = args;
    if (!tenantId || Boolean(referrerTenantId) === Boolean(partnerId)) {
      throw imobError('Informe o cliente indicado e quem indicou.');
    }
    if (tenantId === referrerTenantId) throw imobError('O cliente não pode indicar a si mesmo.');
    const res = await db.query(
      `INSERT INTO ig_referrals (tenant_id, referrer_tenant_id, partner_id) VALUES ($1, $2, $3)
       ON CONFLICT (tenant_id) DO UPDATE SET referrer_tenant_id = EXCLUDED.referrer_tenant_id, partner_id = EXCLUDED.partner_id
         WHERE ig_referrals.rewarded_at IS NULL
       RETURNING id`,
      [tenantId, referrerTenantId, partnerId],
    );
    if (!res.rows[0]) throw imobError('Esta indicação já foi premiada.', 409);
    return { ok: true };
  }

  return {
    queries: { 'imob:getMyReferrals': getMyReferrals, 'imob:adminListReferrals': adminListReferrals },
    mutations: { 'imob:adminSaveReferralPartner': adminSaveReferralPartner, 'imob:adminSetReferral': adminSetReferral },
  };
}
