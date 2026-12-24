// ImobGrowth ERP — push diário ao gestor com os aluguéis a cobrar (padrão de task_reminders.js).

import { imobTenantTopic } from '../task_reminders.js';
import { planLimits } from '../team.js';

const TIME_ZONE = 'America/Sao_Paulo';

export async function runImobRentReminders({ db, send, now = new Date() }) {
  const parts = Object.fromEntries(
    new Intl.DateTimeFormat('en-CA', {
      timeZone: TIME_ZONE, year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', hourCycle: 'h23',
    }).formatToParts(now).map((p) => [p.type, p.value]),
  );
  const hour = Number(parts.hour);
  if (hour < 8 || hour > 11) return { sent: 0 };
  const day = `${parts.year}-${parts.month}-${parts.day}`;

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
