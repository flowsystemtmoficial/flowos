import { fitflowPool } from './db_fitflow.js';

export const LATE_GRACE_DAYS = 3;

export const PAYMENT_PENDING_WINDOW_SQL = `
  p.status IN ('pending', 'late')
  AND p.due_date::date <= CURRENT_DATE
  AND p.due_date::date > CURRENT_DATE - INTERVAL '${LATE_GRACE_DAYS} days'
`;

export const PAYMENT_LATE_WINDOW_SQL = `
  p.status IN ('pending', 'late')
  AND p.due_date::date <= CURRENT_DATE - INTERVAL '${LATE_GRACE_DAYS} days'
`;

export function memberPaymentStatusSql(memberAlias = 'm') {
  const m = memberAlias;
  return `
    CASE
      WHEN ${m}.status IN ('inactive', 'suspended') THEN 'cancelled_month'
      WHEN ${m}.partnership_approval_status = 'approved' THEN 'paid'
      WHEN NOT EXISTS (
        SELECT 1 FROM payments p
        WHERE p.member_id = ${m}.id AND p.status IN ('pending', 'late')
      ) THEN 'paid'
      ELSE COALESCE((
        SELECT CASE
          WHEN p.due_date::date > CURRENT_DATE THEN 'paid'
          WHEN p.due_date::date > CURRENT_DATE - INTERVAL '${LATE_GRACE_DAYS} days' THEN 'pending'
          ELSE 'late'
        END
        FROM payments p
        WHERE p.member_id = ${m}.id AND p.status IN ('pending', 'late')
        ORDER BY p.due_date ASC
        LIMIT 1
      ), 'paid')
    END
  `;
}

export function buildMembersOrderBy(sortBy = 'date_desc', memberAlias = 'members') {
  const statusSql = memberPaymentStatusSql(memberAlias);
  switch (sortBy) {
    case 'date_asc':
      return `${memberAlias}.created_at ASC NULLS LAST, ${memberAlias}.name ASC`;
    case 'status_late_first':
      return `CASE (${statusSql}) WHEN 'late' THEN 0 WHEN 'pending' THEN 1 ELSE 2 END ASC, ${memberAlias}.name ASC`;
    case 'date_desc':
    default:
      return `${memberAlias}.created_at DESC NULLS LAST, ${memberAlias}.name ASC`;
  }
}

export function toMemberCreatedAtMs(value) {
  if (value instanceof Date) return value.getTime();
  if (typeof value === 'number' && Number.isFinite(value)) return value;
  if (typeof value === 'string' && value.trim()) {
    const ms = new Date(value).getTime();
    return Number.isNaN(ms) ? 0 : ms;
  }
  return 0;
}

function formatDateOnly(value) {
  if (!value) return null;
  if (typeof value === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(value.trim())) {
    return value.trim();
  }
  const d = value instanceof Date ? value : new Date(value);
  if (Number.isNaN(d.getTime())) return null;
  const year = d.getUTCFullYear();
  const month = String(d.getUTCMonth() + 1).padStart(2, '0');
  const day = String(d.getUTCDate()).padStart(2, '0');
  return `${year}-${month}-${day}`;
}

export function getTodayDateOnly() {
  const now = new Date();
  const year = now.getFullYear();
  const month = String(now.getMonth() + 1).padStart(2, '0');
  const day = String(now.getDate()).padStart(2, '0');
  return `${year}-${month}-${day}`;
}

export function daysBetweenDateOnly(fromDateOnly, toDateOnly) {
  const [fy, fm, fd] = fromDateOnly.split('-').map(Number);
  const [ty, tm, td] = toDateOnly.split('-').map(Number);
  const fromMs = Date.UTC(fy, fm - 1, fd);
  const toMs = Date.UTC(ty, tm - 1, td);
  return Math.floor((toMs - fromMs) / (24 * 60 * 60 * 1000));
}

export function resolveMemberStatusFromDueDate(dueDateOnly, todayOnly = getTodayDateOnly()) {
  if (!dueDateOnly) return 'paid';
  const daysSinceDue = daysBetweenDateOnly(dueDateOnly, todayOnly);
  if (daysSinceDue < 0) return 'paid';
  if (daysSinceDue < LATE_GRACE_DAYS) return 'pending';
  return 'late';
}

function addMonthsToReferenceMonth(referenceMonth, months = 1) {
  const [year, month] = referenceMonth.split('-').map(Number);
  const date = new Date(year, month - 1 + months, 1);
  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}`;
}

function buildDueDateForReferenceMonth(referenceMonth, dueDay) {
  const [year, month] = referenceMonth.split('-').map(Number);
  const safeDueDay = Math.min(Math.max(Number(dueDay) || 10, 1), 28);
  const lastDayOfMonth = new Date(year, month, 0).getDate();
  const day = Math.min(safeDueDay, lastDayOfMonth);
  return `${year}-${String(month).padStart(2, '0')}-${String(day).padStart(2, '0')}`;
}

async function resolveMemberBillingAmounts({ planId, monthlyAmount, discountAmount }) {
  let monthlyCents = Math.round((Number(monthlyAmount) || 0) * 100);
  const discountCents = Math.round((Number(discountAmount) || 0) * 100);

  if (planId && monthlyCents <= 0) {
    const planRes = await fitflowPool.query(
      'SELECT price_cents FROM fit_plans WHERE id = $1 LIMIT 1',
      [planId]
    );
    if (planRes.rows[0]) {
      monthlyCents = planRes.rows[0].price_cents || 0;
    }
  }

  return {
    monthlyCents,
    discountCents,
    finalCents: Math.max(monthlyCents - discountCents, 0),
  };
}

export async function ensureNextMonthlyPayment({
  memberId,
  fromReferenceMonth,
  organizationId,
}) {
  if (!memberId || !fromReferenceMonth) return null;

  const memberRes = await fitflowPool.query(
    `SELECT id, organization_id, plan_id, monthly_amount, discount_amount, due_day,
            partnership_approval_status, status
     FROM members
     WHERE id = $1
     LIMIT 1`,
    [memberId]
  );
  const member = memberRes.rows[0];
  if (!member) return null;
  if (member.partnership_approval_status === 'approved') return null;
  if (member.status && member.status !== 'active') return null;

  const nextReferenceMonth = addMonthsToReferenceMonth(fromReferenceMonth, 1);

  const existingPaymentRes = await fitflowPool.query(
    `SELECT id FROM payments
     WHERE member_id = $1 AND reference_month = $2 AND type = 'monthly'
     LIMIT 1`,
    [memberId, nextReferenceMonth]
  );
  if (existingPaymentRes.rows.length > 0) return existingPaymentRes.rows[0].id;

  const billing = await resolveMemberBillingAmounts({
    planId: member.plan_id,
    monthlyAmount: (member.monthly_amount || 0) / 100,
    discountAmount: (member.discount_amount || 0) / 100,
  });

  const amountCents = billing.finalCents;
  if (amountCents <= 0) return null;

  let planName = null;
  if (member.plan_id) {
    const planRes = await fitflowPool.query(
      'SELECT name FROM fit_plans WHERE id = $1 LIMIT 1',
      [member.plan_id]
    );
    planName = planRes.rows[0]?.name || null;
  }

  const orgId = organizationId || member.organization_id;
  const dueDateOnly = buildDueDateForReferenceMonth(nextReferenceMonth, member.due_day);
  const notes = planName
    ? `Mensalidade ${nextReferenceMonth} - ${planName}`
    : `Mensalidade ${nextReferenceMonth}`;

  const insertRes = await fitflowPool.query(
    `INSERT INTO payments (
       id, organization_id, member_id, reference_month, due_date, expected_amount,
       paid_amount, status, type, notes, created_at, updated_at
     )
     VALUES (
       uuid_generate_v4(), $1, $2, $3, $4::date, $5,
       0, 'pending', 'monthly', $6, NOW(), NOW()
     )
     RETURNING id`,
    [orgId, memberId, nextReferenceMonth, dueDateOnly, amountCents, notes]
  );

  const paymentId = insertRes.rows[0]?.id || null;
  await syncMemberPaymentStatus(memberId);
  return paymentId;
}

export async function syncMemberPaymentStatus(memberId) {
  try {
    const memberRes = await fitflowPool.query(
      'SELECT partnership_approval_status, status FROM members WHERE id = $1 LIMIT 1',
      [memberId]
    );
    const member = memberRes.rows[0];
    if (!member) return;

    if (member.status && member.status !== 'active') {
      await fitflowPool.query(
        `UPDATE members
         SET payment_status = 'cancelled_month', final_amount = 0, updated_at = NOW()
         WHERE id = $1`,
        [memberId]
      );
      return;
    }

    if (member.partnership_approval_status === 'approved') {
      await fitflowPool.query(
        `UPDATE members
         SET payment_status = 'paid', final_amount = 0, updated_at = NOW()
         WHERE id = $1`,
        [memberId]
      );
      return;
    }

    const unpaidPaymentsRes = await fitflowPool.query(
      `SELECT id, status, expected_amount, due_date
       FROM payments
       WHERE member_id = $1 AND status IN ('pending', 'late')
       ORDER BY due_date ASC`,
      [memberId]
    );

    const todayOnly = getTodayDateOnly();
    let paymentStatus = 'paid';
    let finalAmount = 0;
    let dueDay = 10;

    if (unpaidPaymentsRes.rows.length > 0) {
      const oldestUnpaid = unpaidPaymentsRes.rows[0];
      const dueDateOnly = formatDateOnly(oldestUnpaid.due_date);
      paymentStatus = resolveMemberStatusFromDueDate(dueDateOnly, todayOnly);
      finalAmount = oldestUnpaid.expected_amount || 0;
      dueDay = dueDateOnly ? parseInt(dueDateOnly.split('-')[2], 10) : 10;

      for (const payment of unpaidPaymentsRes.rows) {
        const paymentDueDate = formatDateOnly(payment.due_date);
        const derivedStatus = resolveMemberStatusFromDueDate(paymentDueDate, todayOnly);
        const nextPaymentStatus = derivedStatus === 'late' ? 'late' : 'pending';
        if (payment.status !== nextPaymentStatus) {
          await fitflowPool.query(
            `UPDATE payments SET status = $1, updated_at = NOW() WHERE id = $2`,
            [nextPaymentStatus, payment.id]
          );
        }
      }
    }

    await fitflowPool.query(
      `UPDATE members
       SET payment_status = $1, final_amount = $2, due_day = $3, updated_at = NOW()
       WHERE id = $4`,
      [paymentStatus, finalAmount, dueDay, memberId]
    );
  } catch (err) {
    console.error(`[FitFlow Billing Sync] Erro ao sincronizar status de pagamento do membro ${memberId}:`, err.message);
  }
}

async function ensureCurrentMonthlyPaymentIfNeeded(member) {
  if (!member || member.status !== 'active') return;
  if (member.partnership_approval_status === 'approved') return;

  const billing = await resolveMemberBillingAmounts({
    planId: member.plan_id,
    monthlyAmount: (member.monthly_amount || 0) / 100,
    discountAmount: (member.discount_amount || 0) / 100,
  });
  if (billing.finalCents <= 0) return;

  const now = new Date();
  const referenceMonth = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}`;

  const existingPaymentRes = await fitflowPool.query(
    `SELECT id FROM payments
     WHERE member_id = $1 AND reference_month = $2 AND type = 'monthly'
     LIMIT 1`,
    [member.id, referenceMonth]
  );
  if (existingPaymentRes.rows.length > 0) return;

  let planName = null;
  if (member.plan_id) {
    const planRes = await fitflowPool.query(
      'SELECT name FROM fit_plans WHERE id = $1 LIMIT 1',
      [member.plan_id]
    );
    planName = planRes.rows[0]?.name || null;
  }

  const dueDateOnly = buildDueDateForReferenceMonth(referenceMonth, member.due_day);
  const notes = planName
    ? `Mensalidade ${referenceMonth} - ${planName}`
    : `Mensalidade ${referenceMonth}`;

  await fitflowPool.query(
    `INSERT INTO payments (
       id, organization_id, member_id, reference_month, due_date, expected_amount,
       paid_amount, status, type, notes, created_at, updated_at
     )
     VALUES (
       uuid_generate_v4(), $1, $2, $3, $4::date, $5,
       0, 'pending', 'monthly', $6, NOW(), NOW()
     )`,
    [member.organization_id, member.id, referenceMonth, dueDateOnly, billing.finalCents, notes]
  );
}

export async function applyMemberMembershipStatus({
  memberId,
  organizationId,
  status,
  reason,
}) {
  const memberRes = await fitflowPool.query(
    `SELECT id, organization_id, plan_id, monthly_amount, discount_amount, due_day,
            partnership_approval_status, status
     FROM members
     WHERE id = $1
     LIMIT 1`,
    [memberId]
  );
  const member = memberRes.rows[0];
  if (!member) throw new Error('Membro não encontrado.');
  if (organizationId && member.organization_id !== organizationId) {
    throw new Error('Membro não encontrado.');
  }

  const normalizedStatus = String(status || '').trim().toLowerCase();
  if (!['active', 'inactive', 'suspended'].includes(normalizedStatus)) {
    throw new Error('Status inválido.');
  }

  if (normalizedStatus === 'inactive' || normalizedStatus === 'suspended') {
    const cancelReason = String(reason || '').trim()
      || (normalizedStatus === 'suspended'
        ? 'Assinatura pausada pelo CT'
        : 'Aluno desativado pelo CT');

    await fitflowPool.query(
      `UPDATE payments
       SET status = 'cancelled', cancel_reason = $1, updated_at = NOW()
       WHERE member_id = $2
         AND status IN ('pending', 'late')
         AND type = 'monthly'`,
      [cancelReason, memberId]
    );

    await fitflowPool.query(
      `UPDATE members
       SET status = $1, payment_status = 'cancelled_month', final_amount = 0, updated_at = NOW()
       WHERE id = $2`,
      [normalizedStatus, memberId]
    );
    return;
  }

  await fitflowPool.query(
    `UPDATE members SET status = 'active', updated_at = NOW() WHERE id = $1`,
    [memberId]
  );

  const refreshedMemberRes = await fitflowPool.query(
    `SELECT id, organization_id, plan_id, monthly_amount, discount_amount, due_day,
            partnership_approval_status, status
     FROM members
     WHERE id = $1
     LIMIT 1`,
    [memberId]
  );
  const refreshedMember = refreshedMemberRes.rows[0];
  await ensureCurrentMonthlyPaymentIfNeeded(refreshedMember);
  await syncMemberPaymentStatus(memberId);
}
