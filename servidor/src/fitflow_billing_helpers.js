import { fitflowPool } from './db_fitflow.js';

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

  return insertRes.rows[0]?.id || null;
}

export async function syncMemberPaymentStatus(memberId) {
  try {
    const memberRes = await fitflowPool.query(
      'SELECT partnership_approval_status FROM members WHERE id = $1 LIMIT 1',
      [memberId]
    );
    if (memberRes.rows[0]?.partnership_approval_status === 'approved') {
      await fitflowPool.query(
        `UPDATE members
         SET payment_status = 'paid', final_amount = 0, updated_at = NOW()
         WHERE id = $1`,
        [memberId]
      );
      return;
    }

    const unpaidPaymentsRes = await fitflowPool.query(
      `SELECT status, expected_amount, due_date
       FROM payments
       WHERE member_id = $1 AND status IN ('pending', 'late')
       ORDER BY due_date ASC`,
      [memberId]
    );

    let paymentStatus = 'paid';
    let finalAmount = 0;
    let dueDay = 10;

    if (unpaidPaymentsRes.rows.length > 0) {
      const oldestUnpaid = unpaidPaymentsRes.rows[0];
      const now = new Date();
      const dueDate = new Date(oldestUnpaid.due_date);
      const dueDateOnly = formatDateOnly(oldestUnpaid.due_date);

      paymentStatus = (dueDate < now || oldestUnpaid.status === 'late') ? 'late' : 'pending';
      finalAmount = oldestUnpaid.expected_amount || 0;
      dueDay = dueDateOnly ? parseInt(dueDateOnly.split('-')[2], 10) : dueDate.getUTCDate();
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
