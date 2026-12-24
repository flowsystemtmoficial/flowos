// ImobGrowth — lead que ninguém respondeu no prazo volta para a roleta.
// Só enxerga ações feitas no app ou no painel: resposta mandada direto do celular não é vista.

import { logLeadEvent } from './crm.js';
import { entryStage, openKeys } from './stages.js';
import { imobUserTopic } from './task_reminders.js';

const TIME_ZONE = 'America/Sao_Paulo';
// Fora deste horário (Brasília) nada é repassado, e o prazo só começa a contar às 8h.
const FIRST_HOUR = 8;
const LAST_HOUR = 20;
export const MAX_REASSIGNS = 2;

function localNow(now) {
  const parts = Object.fromEntries(
    new Intl.DateTimeFormat('en-CA', {
      timeZone: TIME_ZONE, year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', hourCycle: 'h23',
    }).formatToParts(now).map((p) => [p.type, p.value]),
  );
  return { day: `${parts.year}-${parts.month}-${parts.day}`, hour: Number(parts.hour) };
}

/**
 * @param {object} deps
 * @param {{query: Function}} deps.db
 * @param {?(message: object) => Promise<unknown>} deps.send  push; null quando o Firebase não está configurado
 */
export async function runImobLeadRedistribution({ db, send = null, now = new Date() }) {
  const { day, hour } = localNow(now);
  if (hour < FIRST_HOUR || hour >= LAST_HOUR) return { moved: 0 };

  const due = await db.query(
    `SELECT l.id, l.tenant_id, l.status, l.assigned_to, l.ai_handoff_at, t.lead_stages
       FROM ig_leads l JOIN ig_tenants t ON t.id = l.tenant_id
      WHERE t.status = 'active' AND t.lead_rotation = TRUE AND t.rotation_sla_minutes IS NOT NULL
        AND l.response_tracked AND l.first_response_at IS NULL AND l.source <> 'whatsapp_click'
        AND l.assigned_to IS NOT NULL AND l.assigned_at IS NOT NULL AND l.rotation_count < ${MAX_REASSIGNS}
        AND l.created_at >= t.rotation_sla_since
        AND GREATEST(l.assigned_at, ($1::date + time '0${FIRST_HOUR}:00') AT TIME ZONE '${TIME_ZONE}')
              <= $2::timestamptz - make_interval(mins => t.rotation_sla_minutes)
      ORDER BY l.assigned_at LIMIT 200`,
    [day, now.toISOString()],
  );

  let moved = 0;
  for (const lead of due.rows) {
    // O assistente avança o lead para a segunda etapa ao passar adiante: ali ele ainda espera resposta.
    const handedOff = lead.ai_handoff_at && lead.status === openKeys(lead)[1];
    if (lead.status !== entryStage(lead) && !handedOff) continue;
    try {
      const next = (await db.query(
        `UPDATE ig_members SET last_assigned_at = NOW()
          WHERE user_id = (
            SELECT m.user_id FROM ig_members m
              JOIN auth_users u ON u.id::text = m.user_id AND u.active = true
             WHERE m.tenant_id = $1 AND m.in_rotation AND m.user_id <> $2
             ORDER BY m.last_assigned_at ASC NULLS FIRST, m.created_at ASC
             LIMIT 1 FOR UPDATE OF m SKIP LOCKED)
          RETURNING user_id, name`,
        [lead.tenant_id, lead.assigned_to],
      )).rows[0];
      if (!next) continue;

      // Só troca se o lead continua com o mesmo corretor e sem resposta.
      const updated = await db.query(
        `UPDATE ig_leads SET assigned_to = $4, assigned_at = NOW(), rotation_count = rotation_count + 1, updated_at = NOW()
          WHERE id = $1 AND tenant_id = $2 AND assigned_to = $3 AND first_response_at IS NULL RETURNING id`,
        [lead.id, lead.tenant_id, lead.assigned_to, next.user_id],
      );
      if (!updated.rows.length) continue;
      await db.query('UPDATE ig_tasks SET assigned_to = $3 WHERE lead_id = $1 AND tenant_id = $2 AND done_at IS NULL', [
        lead.id, lead.tenant_id, next.user_id,
      ]);
      await logLeadEvent(db, lead.tenant_id, lead.id, 'transfer', `Repassado para ${next.name || 'outro corretor'} por falta de resposta`);
      moved += 1;
      // Sem dados do lead: a notificação aparece na tela bloqueada.
      await send?.({
        topic: imobUserTopic(next.user_id),
        notification: { title: 'Lead repassado para você', body: 'Um contato está aguardando resposta.' },
      });
    } catch (err) {
      console.error('[ImobGrowth] repasse de lead:', err.message);
    }
  }
  return { moved };
}
