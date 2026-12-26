// ImobGrowth — push diário com as visitas e retornos do dia (tópico Firebase por cliente).

const TIME_ZONE = 'America/Sao_Paulo';
// Só envia neste intervalo (hora de Brasília), para não acordar o corretor após um restart.
const FIRST_HOUR = 8;
const LAST_HOUR = 11;

export const imobTenantTopic = (tenantId) => `imob_tenant_${tenantId}`;
/** Tópico de um membro da equipe (auth_users.id). */
export const imobUserTopic = (userId) => `imob_user_${userId}`;

function localNow(now) {
  const parts = Object.fromEntries(
    new Intl.DateTimeFormat('en-CA', {
      timeZone: TIME_ZONE, year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', hourCycle: 'h23',
    }).formatToParts(now).map((p) => [p.type, p.value]),
  );
  return { day: `${parts.year}-${parts.month}-${parts.day}`, hour: Number(parts.hour) };
}

/**
 * No máximo um push por responsável por dia. O texto não leva dados do lead: o tópico é por cliente
 * e a notificação aparece na tela bloqueada.
 *
 * @param {object} deps
 * @param {{query: Function}} deps.db
 * @param {(message: object) => Promise<unknown>} deps.send  ex.: admin.messaging().send
 */
export async function runImobTaskReminders({ db, send, now = new Date() }) {
  const { day, hour } = localNow(now);
  if (hour < FIRST_HOUR || hour > LAST_HOUR) return { sent: 0 };

  const res = await db.query(
    `SELECT t.id, k.assigned_to, COUNT(*)::int AS n
       FROM ig_tasks k JOIN ig_tenants t ON t.id = k.tenant_id
      WHERE t.status = 'active' AND k.done_at IS NULL
        AND (k.due_at AT TIME ZONE '${TIME_ZONE}')::date <= $1::date
        AND t.last_task_reminder_on IS DISTINCT FROM $1::date
      GROUP BY t.id, k.assigned_to`,
    [day],
  );

  let sent = 0;
  for (const row of res.rows) {
    try {
      await send({
        // Sem responsável, vai para o gestor (tópico do cliente).
        topic: row.assigned_to ? imobUserTopic(row.assigned_to) : imobTenantTopic(row.id),
        notification: {
          title: 'Sua agenda de hoje',
          body: row.n === 1 ? 'Você tem 1 visita ou retorno pendente.' : `Você tem ${row.n} visitas e retornos pendentes.`,
        },
        data: { route: '/imobgrowth/agenda' },
      });
      await db.query('UPDATE ig_tenants SET last_task_reminder_on = $2 WHERE id = $1', [row.id, day]);
      sent += 1;
    } catch (err) {
      console.error('[ImobGrowth] push da agenda:', err.message);
    }
  }
  return { sent };
}
