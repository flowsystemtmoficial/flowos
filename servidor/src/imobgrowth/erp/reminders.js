// ImobGrowth ERP — régua: push diário ao gestor (padrão de task_reminders.js) e e-mail ao inquilino.

import { imobTenantTopic } from '../task_reminders.js';
import { planLimits } from '../team.js';

const TIME_ZONE = 'America/Sao_Paulo';

/** Dia e hora em Brasília; fora da janela da manhã, devolve null. */
function morning(now) {
  const parts = Object.fromEntries(
    new Intl.DateTimeFormat('en-CA', {
      timeZone: TIME_ZONE, year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', hourCycle: 'h23',
    }).formatToParts(now).map((p) => [p.type, p.value]),
  );
  const hour = Number(parts.hour);
  return hour < 8 || hour > 11 ? null : `${parts.year}-${parts.month}-${parts.day}`;
}

export async function runImobRentReminders({ db, send, now = new Date() }) {
  const day = morning(now);
  if (!day) return { sent: 0 };

  const res = await db.query(
    `SELECT t.id, t.plan_id, COUNT(*)::int AS n FROM ig_rent_charges h JOIN ig_tenants t ON t.id = h.tenant_id
      WHERE t.status = 'active' AND h.status = 'open' AND h.due_date <= $1::date
        AND t.last_rent_reminder_on IS DISTINCT FROM $1::date
      GROUP BY t.id`,
    [day],
  );

  let sent = 0;
  for (const row of res.rows) {
    try {
      if (!(await planLimits(db, row)).erp) continue;
      await send({
        topic: imobTenantTopic(row.id),
        notification: {
          title: 'Aluguéis a cobrar',
          body: row.n === 1 ? 'Há 1 aluguel vencido ou vencendo hoje.' : `Há ${row.n} aluguéis vencidos ou vencendo hoje.`,
        },
      });
      await db.query('UPDATE ig_tenants SET last_rent_reminder_on = $2 WHERE id = $1', [row.id, day]);
      sent += 1;
    } catch (err) {
      console.error('[ImobGrowth] push de cobrança:', err.message);
    }
  }
  return { sent };
}

/** Dias em relação ao vencimento em que o inquilino recebe e-mail. */
const EMAIL_STEPS = { before: 3, due: 0, late: -3 };
const EMAIL_SUBJECTS = { before: 'Seu aluguel vence em 3 dias', due: 'Seu aluguel vence hoje', late: 'Aluguel em atraso' };

const escapeHtml = (value) => String(value ?? '').replace(/[&<>"']/g, (ch) => `&#${ch.charCodeAt(0)};`);
const brDate = (iso) => iso.split('-').reverse().join('/');
const brMoney = (value) => Number(value).toLocaleString('pt-BR', { style: 'currency', currency: 'BRL' });

export function rentEmail(kind, row) {
  const lines = [
    `Olá, ${row.renter_name}!`,
    kind === 'late'
      ? `O aluguel de ${row.property_title}, no valor de ${brMoney(row.total)}, venceu em ${brDate(row.due_date)} e ainda consta em aberto.`
      : `O aluguel de ${row.property_title}, no valor de ${brMoney(row.total)}, vence em ${brDate(row.due_date)}.`,
    row.gateway_url ? `Pague por boleto ou Pix: ${row.gateway_url}` : null,
    'Se já pagou, desconsidere este aviso.',
    [row.agency_name, row.agency_whatsapp, row.agency_email].filter(Boolean).join(' · '),
  ].filter(Boolean);
  return {
    subject: `${EMAIL_SUBJECTS[kind]} - ${row.agency_name}`,
    text: lines.join('\n\n'),
    html: lines.map((line) => `<p>${escapeHtml(line)}</p>`).join(''),
  };
}

export async function runImobRentEmails({ db, send, now = new Date() }) {
  const day = morning(now);
  if (!day) return { sent: 0 };
  let sent = 0;
  const allowed = new Map();
  for (const [kind, offset] of Object.entries(EMAIL_STEPS)) {
    const res = await db.query(
      `SELECT h.id, h.tenant_id, t.plan_id, t.name AS agency_name, t.email AS agency_email, t.whatsapp AS agency_whatsapp,
              to_char(h.due_date, 'YYYY-MM-DD') AS due_date, h.gateway_url, c.property_title, r.name AS renter_name, r.email,
              (SELECT COALESCE(SUM(CASE WHEN i.kind = 'discount' THEN -i.amount ELSE i.amount END), 0)
                 FROM ig_rent_charge_items i WHERE i.charge_id = h.id) AS total
         FROM ig_rent_charges h
         JOIN ig_tenants t ON t.id = h.tenant_id
         JOIN ig_rent_contracts c ON c.id = h.contract_id
         JOIN ig_people r ON r.id = c.renter_id
        WHERE t.status = 'active' AND t.rent_email_reminders AND h.status = 'open' AND r.email IS NOT NULL
          AND h.due_date = $1::date + $2::int
          AND NOT EXISTS (SELECT 1 FROM ig_rent_reminders m WHERE m.charge_id = h.id AND m.kind = $3)
        LIMIT 500`,
      [day, offset, kind],
    );
    for (const row of res.rows) {
      try {
        if (!allowed.has(row.tenant_id)) allowed.set(row.tenant_id, (await planLimits(db, { plan_id: row.plan_id })).erp);
        if (!allowed.get(row.tenant_id)) continue;
        // Reserva antes de enviar: duas execuções não mandam o mesmo aviso.
        const claim = await db.query(
          'INSERT INTO ig_rent_reminders (charge_id, kind) VALUES ($1, $2) ON CONFLICT DO NOTHING RETURNING charge_id',
          [row.id, kind],
        );
        if (!claim.rows.length) continue;
        try {
          await send({ to: row.email, ...rentEmail(kind, row) });
        } catch (err) {
          await db.query('DELETE FROM ig_rent_reminders WHERE charge_id = $1 AND kind = $2', [row.id, kind]);
          throw err;
        }
        await db.query(
          "INSERT INTO ig_rent_contacts (tenant_id, charge_id, note, created_by) VALUES ($1, $2, $3, 'Régua automática')",
          [row.tenant_id, row.id, `E-mail enviado: ${EMAIL_SUBJECTS[kind]}`],
        );
        sent += 1;
      } catch (err) {
        console.error('[ImobGrowth] e-mail de cobrança:', err.message);
      }
    }
  }
  return { sent };
}
