import { fitflowPool } from '../db_fitflow.js';
import { toConvex } from './convex_emu_core.js';

async function resolveStudentContext(getFitflowUser, findMemberByEmailAndOrg, req) {
  const user = await getFitflowUser(req);
  if (!user || !user.organization_id) {
    throw new Error('Não autorizado.');
  }
  const member = await findMemberByEmailAndOrg(user.email, user.organization_id);
  if (!member) {
    throw new Error('Aluno não encontrado neste CT.');
  }
  return { user, member };
}

/** Inscrição do atleta no evento: prioriza member do CT; senão qualquer member com o mesmo e-mail. */
async function findRegistrationForStudentEmail({ eventId, memberId, email }) {
  const byMember = await fitflowPool.query(
    `SELECT id, status, payment_id, student_id
     FROM fit_event_registrations
     WHERE event_id = $1 AND student_id = $2
     LIMIT 1`,
    [eventId, memberId]
  );
  if (byMember.rows[0]) return byMember.rows[0];

  const normalizedEmail = String(email || '').toLowerCase().trim();
  if (!normalizedEmail) return null;

  const byEmail = await fitflowPool.query(
    `SELECT r.id, r.status, r.payment_id, r.student_id
     FROM fit_event_registrations r
     JOIN members m ON m.id = r.student_id
     WHERE r.event_id = $1
       AND LOWER(TRIM(m.email)) = $2
       AND r.status <> 'cancelled'
     ORDER BY r.created_at DESC
     LIMIT 1`,
    [eventId, normalizedEmail]
  );
  return byEmail.rows[0] || null;
}

export function createStudentEventHandlers({ getFitflowUser, findMemberByEmailAndOrg }) {
  const studentEventQueries = {
    // events:listMyEvents — eventos publicados do CT + inscrição do aluno
    'events:listMyEvents': async (req) => {
      const user = await getFitflowUser(req);
      if (!user || !user.organization_id) return [];

      const member = await findMemberByEmailAndOrg(user.email, user.organization_id);
      if (!member) return [];

      const eventsRes = await fitflowPool.query(
        `SELECT *
         FROM fit_events
         WHERE organization_id = $1
           AND status IN ('published', 'completed')
         ORDER BY starts_at DESC`,
        [user.organization_id]
      );

      const email = String(user.email || member.email || '').toLowerCase().trim();
      // Casa inscrição pelo member do CT OU pelo mesmo e-mail (ex.: atleta OPEM duplicado)
      const regsRes = await fitflowPool.query(
        `SELECT DISTINCT ON (r.event_id)
            r.id, r.event_id, r.status, r.payment_id
         FROM fit_event_registrations r
         JOIN fit_events e ON e.id = r.event_id
         JOIN members m ON m.id = r.student_id
         WHERE e.organization_id = $1
           AND (
             r.student_id = $2
             OR LOWER(TRIM(m.email)) = $3
           )
         ORDER BY r.event_id,
                  CASE WHEN r.student_id = $2 THEN 0 ELSE 1 END,
                  CASE WHEN r.status = 'cancelled' THEN 1 ELSE 0 END,
                  r.created_at DESC`,
        [user.organization_id, member.id, email]
      );
      const regsByEvent = new Map(regsRes.rows.map((r) => [r.event_id, r]));

      return eventsRes.rows.map((row) => {
        const event = toConvex(row);
        // BIGINT do Postgres vem como string no node-pg — o app Flutter espera num
        for (const key of [
          'startsAt',
          'endsAt',
          'registrationOpensAt',
          'registrationClosesAt',
          'priceCents',
          'capacity',
        ]) {
          if (event[key] != null && event[key] !== '') {
            const n = Number(event[key]);
            event[key] = Number.isFinite(n) ? n : null;
          }
        }
        const reg = regsByEvent.get(row.id);
        event.myRegistration = reg && reg.status !== 'cancelled'
          ? {
              _id: reg.id,
              status: reg.status,
              paymentId: reg.payment_id,
            }
          : null;
        return event;
      });
    },
  };

  const studentEventMutations = {
    // events:registerInternal — inscrição do aluno logado
    'events:registerInternal': async (req, args) => {
      const { user, member } = await resolveStudentContext(
        getFitflowUser,
        findMemberByEmailAndOrg,
        req
      );

      const eventId = args.eventId;
      if (!eventId) throw new Error('ID do evento é obrigatório.');

      const evRes = await fitflowPool.query(
        `SELECT * FROM fit_events
         WHERE id = $1 AND organization_id = $2
         LIMIT 1`,
        [eventId, user.organization_id]
      );
      const event = evRes.rows[0];
      if (!event) throw new Error('Evento não encontrado.');
      if (event.status !== 'published') {
        throw new Error('Este evento não está aberto para inscrição.');
      }

      const now = Date.now();
      if (event.registration_opens_at != null && now < Number(event.registration_opens_at)) {
        throw new Error('Inscrições ainda não abriram.');
      }
      if (event.registration_closes_at != null && now > Number(event.registration_closes_at)) {
        throw new Error('Inscrições encerradas.');
      }

      const existing = await findRegistrationForStudentEmail({
        eventId,
        memberId: member.id,
        email: user.email || member.email,
      });
      if (existing && existing.status !== 'cancelled') {
        // Se a inscrição está em member duplicado (OPEM), religa ao member do CT
        if (existing.student_id !== member.id) {
          await fitflowPool.query(
            `UPDATE fit_event_registrations
             SET student_id = $1, updated_at = NOW()
             WHERE id = $2`,
            [member.id, existing.id]
          );
        }
        const priceCents = parseInt(event.price_cents || 0, 10);
        const paidStatuses = ['confirmed', 'checked_in', 'paid'];
        const needsPayment =
          priceCents > 0 &&
          !paidStatuses.includes(existing.status) &&
          existing.status !== 'waitlist';
        return {
          success: true,
          registrationId: existing.id,
          status: existing.status,
          needsPayment,
          paymentId: existing.payment_id || null,
        };
      }

      const priceCents = parseInt(event.price_cents || 0, 10);
      let status = 'confirmed';
      if (priceCents > 0 || event.requires_approval) {
        status = 'pending';
      }

      if (event.capacity != null) {
        const countRes = await fitflowPool.query(
          `SELECT COUNT(*)::int AS c
           FROM fit_event_registrations
           WHERE event_id = $1 AND status NOT IN ('cancelled')`,
          [eventId]
        );
        if (countRes.rows[0].c >= event.capacity) {
          status = 'waitlist';
        }
      }

      const upsert = await fitflowPool.query(
        `INSERT INTO fit_event_registrations (event_id, student_id, status)
         VALUES ($1, $2, $3)
         ON CONFLICT (event_id, student_id)
         DO UPDATE SET status = EXCLUDED.status, updated_at = NOW()
         RETURNING id, status, payment_id`,
        [eventId, member.id, status]
      );
      const reg = upsert.rows[0];
      const needsPayment = priceCents > 0 && status !== 'waitlist';

      return {
        success: true,
        registrationId: reg.id,
        status: reg.status,
        needsPayment,
        paymentId: reg.payment_id || null,
      };
    },

    // events:cancelMyRegistration — cancelar inscrição do aluno
    'events:cancelMyRegistration': async (req, args) => {
      const { user, member } = await resolveStudentContext(
        getFitflowUser,
        findMemberByEmailAndOrg,
        req
      );

      const registrationId = args.registrationId;
      if (!registrationId) throw new Error('ID da inscrição é obrigatório.');

      const email = String(user.email || member.email || '').toLowerCase().trim();
      const result = await fitflowPool.query(
        `UPDATE fit_event_registrations r
         SET status = 'cancelled', updated_at = NOW()
         FROM fit_events e, members m
         WHERE r.id = $1
           AND r.event_id = e.id
           AND e.organization_id = $2
           AND m.id = r.student_id
           AND (r.student_id = $3 OR LOWER(TRIM(m.email)) = $4)
         RETURNING r.id`,
        [registrationId, user.organization_id, member.id, email]
      );
      if (result.rows.length === 0) {
        throw new Error('Inscrição não encontrada.');
      }
      return { success: true };
    },
  };

  const studentEventActions = {
    // eventPayments:createEventPaymentCheckout — cria/reusa fatura PIX da inscrição
    'eventPayments:createEventPaymentCheckout': async (req, args) => {
      const { user, member } = await resolveStudentContext(
        getFitflowUser,
        findMemberByEmailAndOrg,
        req
      );

      const registrationId = args.registrationId;
      if (!registrationId) throw new Error('ID da inscrição é obrigatório.');

      const email = String(user.email || member.email || '').toLowerCase().trim();
      const regRes = await fitflowPool.query(
        `SELECT r.id, r.payment_id, r.status, e.price_cents, e.title
         FROM fit_event_registrations r
         JOIN fit_events e ON e.id = r.event_id
         JOIN members m ON m.id = r.student_id
         WHERE r.id = $1
           AND e.organization_id = $2
           AND (r.student_id = $3 OR LOWER(TRIM(m.email)) = $4)
         LIMIT 1`,
        [registrationId, user.organization_id, member.id, email]
      );
      if (regRes.rows.length === 0) {
        throw new Error('Inscrição não encontrada.');
      }

      const reg = regRes.rows[0];
      const priceCents = parseInt(reg.price_cents || 0, 10);
      if (priceCents <= 0) {
        throw new Error('Este evento é gratuito.');
      }

      if (reg.payment_id) {
        const payRes = await fitflowPool.query(
          `SELECT id, status FROM payments WHERE id = $1 LIMIT 1`,
          [reg.payment_id]
        );
        const pay = payRes.rows[0];
        if (pay?.status === 'paid') {
          await fitflowPool.query(
            `UPDATE fit_event_registrations
             SET status = 'paid', updated_at = NOW()
             WHERE id = $1`,
            [registrationId]
          );
          return { paymentId: pay.id, alreadyPaid: true };
        }
        if (pay) {
          return { paymentId: pay.id };
        }
      }

      const payInsert = await fitflowPool.query(
        `INSERT INTO payments
           (id, organization_id, member_id, reference_month, type, expected_amount,
            paid_amount, due_date, status, notes, created_at, updated_at)
         VALUES
           (uuid_generate_v4(), $1, $2, $3, 'event', $4,
            0, NOW() + INTERVAL '1 day', 'pending', $5, NOW(), NOW())
         RETURNING id`,
        [
          user.organization_id,
          member.id,
          new Date().toISOString().substring(0, 7),
          priceCents,
          `Inscrição Evento: ${reg.title}`,
        ]
      );
      const paymentId = payInsert.rows[0].id;

      await fitflowPool.query(
        `UPDATE fit_event_registrations
         SET payment_id = $1, status = 'pending', updated_at = NOW()
         WHERE id = $2`,
        [paymentId, registrationId]
      );

      return { paymentId };
    },
  };

  return { studentEventQueries, studentEventMutations, studentEventActions };
}
