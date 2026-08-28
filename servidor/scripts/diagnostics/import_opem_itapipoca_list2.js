#!/usr/bin/env node
/**
 * Importa lote 2 de inscritos no evento OPEM ITAPIPOCA.
 * Uso na VPS: node scripts/diagnostics/import_opem_itapipoca_list2.js
 */
import { fitflowPool } from '../../src/db_fitflow.js';

const EVENT_ID = '12ec2d08-1a55-4bb5-9b54-033c13f2438f';
const ORG_ID = '133cd55a-1590-4884-9dc6-f442e84d54aa';
const FIRST_LOT_ID = 'f28ab630-bf78-4a4e-b973-f79d28c0cc10';
const FIRST_LOT_CENTS = 4000;

const ATHLETES = [
  { name: 'Filipe Medeiros', belt: 'Azul', weight: '68', paid: false },
  { name: 'Renan Bruno', belt: 'Branca', weight: '80', paid: false },
  { name: 'Jaimeson', belt: 'Azul', weight: '75', paid: false },
  { name: 'Allan', belt: 'Branca', weight: '63', paid: true },
  { name: 'Ana Laura', belt: 'Cinza', weight: '46', paid: true },
  { name: 'Janiel', belt: 'Branca', weight: '55', paid: true },
  { name: 'Erick Medeiros', belt: 'Cinza', weight: '', paid: true },
  { name: 'Eron Medeiros', belt: 'Cinza', weight: '', paid: true },
  { name: 'Deigila Ohara', belt: 'Cinza', weight: '52', paid: false },
  { name: 'BODÃO', belt: 'Azul', weight: '', paid: false },
  { name: 'Everton Moura', belt: 'Azul', weight: '60', paid: true },
  { name: 'Guilherme Alves', belt: 'Azul', weight: '75', paid: true },
  { name: 'Suely Alves', belt: 'Branca', weight: '84', paid: true },
  { name: 'João Kevin Rodrigues de Souza', belt: 'Verde', weight: '', paid: false },
  { name: 'Arthur Galego', belt: 'Branca', weight: '', paid: false },
  { name: 'Ramon', belt: 'Cinza', weight: '78', paid: true },
  { name: 'Rômulo Braga', belt: 'Azul', weight: '', paid: true },
  { name: 'Pedro', belt: 'Branca', weight: '65', paid: true },
  { name: 'Bianca Braga', belt: 'Branca', weight: '', paid: true },
  { name: 'Julio César', belt: 'Azul', weight: '55', paid: true },
  { name: 'Abraão Lucas', belt: 'Azul', weight: '57', paid: true },
];

async function findMember(name) {
  const exact = await fitflowPool.query(
    `SELECT id, name FROM members
     WHERE organization_id = $1 AND lower(trim(name)) = lower(trim($2))
     LIMIT 1`,
    [ORG_ID, name]
  );
  if (exact.rows.length > 0) return exact.rows[0];

  const parts = name.trim().split(/\s+/).filter((p) => p.length > 2);
  if (parts.length === 0) return null;

  for (const part of parts) {
    const res = await fitflowPool.query(
      `SELECT id, name FROM members
       WHERE organization_id = $1 AND name ILIKE $2
       ORDER BY length(name) ASC
       LIMIT 3`,
      [ORG_ID, `%${part}%`]
    );
    if (res.rows.length === 1) return res.rows[0];
    if (res.rows.length > 1) {
      const fullMatch = res.rows.find((r) =>
        r.name.toLowerCase().includes(name.toLowerCase()) ||
        name.toLowerCase().split(' ').every((w) => r.name.toLowerCase().includes(w))
      );
      if (fullMatch) return fullMatch;
    }
  }
  return null;
}

async function ensureMember(name) {
  const existing = await findMember(name);
  if (existing) return existing;

  const slug = name.toLowerCase().replace(/[^a-z0-9]+/g, '.').replace(/^\.+|\.+$/g, '');
  const email = `opem.${slug}.${Date.now()}@import.local`;

  const ins = await fitflowPool.query(
    `INSERT INTO members
     (id, organization_id, name, email, enrollment_date, status, roles, modalities, payment_status, final_amount, created_at, updated_at)
     VALUES (uuid_generate_v4(), $1, $2, $3, NOW(), 'active', $4, '[]', 'paid', 0, NOW(), NOW())
     RETURNING id, name`,
    [ORG_ID, name.trim(), email, ['student']]
  );
  return ins.rows[0];
}

async function markPaid(registrationId, studentId, eventTitle) {
  const payIns = await fitflowPool.query(
    `INSERT INTO payments
     (id, organization_id, member_id, reference_month, type, expected_amount, paid_amount, due_date, status, payment_method, paid_at, notes, created_at, updated_at)
     VALUES (uuid_generate_v4(), $1, $2, $3, 'event', $4, $4, NOW(), 'paid', 'cash', NOW(), $5, NOW(), NOW())
     RETURNING id`,
    [ORG_ID, studentId, new Date().toISOString().substring(0, 7), FIRST_LOT_CENTS, `Inscrição Evento: ${eventTitle}`]
  );

  await fitflowPool.query(
    `UPDATE fit_event_registrations
     SET payment_id = $1, price_lot_id = $2, price_paid_cents = $3, status = 'confirmed', updated_at = NOW()
     WHERE id = $4`,
    [payIns.rows[0].id, FIRST_LOT_ID, FIRST_LOT_CENTS, registrationId]
  );
}

async function main() {
  const eventRes = await fitflowPool.query(
    `SELECT title FROM fit_events WHERE id = $1 LIMIT 1`,
    [EVENT_ID]
  );
  const eventTitle = eventRes.rows[0]?.title || 'OPEM ITAPIPOCA';

  const results = [];

  for (const athlete of ATHLETES) {
    try {
      const member = await ensureMember(athlete.name);
      const regRes = await fitflowPool.query(
        `INSERT INTO fit_event_registrations
         (id, event_id, student_id, status, belt, weight, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, 'pending', $3, $4, NOW(), NOW())
         ON CONFLICT (event_id, student_id)
         DO UPDATE SET belt = EXCLUDED.belt, weight = EXCLUDED.weight, updated_at = NOW()
         RETURNING id`,
        [EVENT_ID, member.id, athlete.belt, athlete.weight || null]
      );

      const registrationId = regRes.rows[0].id;

      if (athlete.paid) {
        await markPaid(registrationId, member.id, eventTitle);
      } else {
        await fitflowPool.query(
          `UPDATE fit_event_registrations SET price_lot_id = NULL, price_paid_cents = NULL, status = 'pending', updated_at = NOW() WHERE id = $1`,
          [registrationId]
        );
      }

      results.push({
        name: athlete.name,
        member: member.name,
        memberId: member.id,
        paid: athlete.paid,
        ok: true,
      });
    } catch (err) {
      results.push({ name: athlete.name, ok: false, error: err.message });
    }
  }

  console.log(JSON.stringify({ imported: results.filter((r) => r.ok).length, total: ATHLETES.length, results }, null, 2));
  await fitflowPool.end();
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
