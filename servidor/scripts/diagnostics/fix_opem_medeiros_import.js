#!/usr/bin/env node
/** Corrige matches errados da importação OPEM list2 */
import { fitflowPool } from '../../src/db_fitflow.js';

const EVENT_ID = '12ec2d08-1a55-4bb5-9b54-033c13f2438f';
const ORG_ID = '133cd55a-1590-4884-9dc6-f442e84d54aa';
const FIRST_LOT_ID = 'f28ab630-bf78-4a4e-b973-f79d28c0cc10';
const FIRST_LOT_CENTS = 4000;
const EDSON_ID = '20e3dba3-a31e-4f61-a02e-88f080e7866b';

const FIXES = [
  { name: 'Filipe Medeiros', belt: 'Azul', weight: '68', paid: false },
  { name: 'Erick Medeiros', belt: 'Cinza', weight: '', paid: true },
  { name: 'Eron Medeiros', belt: 'Cinza', weight: '', paid: true },
];

async function createMember(name) {
  const slug = name.toLowerCase().replace(/[^a-z0-9]+/g, '.');
  const email = `opem.fix.${slug}@import.local`;
  const ins = await fitflowPool.query(
    `INSERT INTO members (id, organization_id, name, email, enrollment_date, status, roles, modalities, payment_status, final_amount, created_at, updated_at)
     VALUES (uuid_generate_v4(), $1, $2, $3, NOW(), 'active', $4, '[]', 'paid', 0, NOW(), NOW()) RETURNING id`,
    [ORG_ID, name, email, ['student']]
  );
  return ins.rows[0].id;
}

async function upsertReg(studentId, belt, weight, paid) {
  const regRes = await fitflowPool.query(
    `INSERT INTO fit_event_registrations (id, event_id, student_id, status, belt, weight, created_at, updated_at)
     VALUES (uuid_generate_v4(), $1, $2, 'pending', $3, $4, NOW(), NOW())
     ON CONFLICT (event_id, student_id) DO UPDATE SET belt = EXCLUDED.belt, weight = EXCLUDED.weight, updated_at = NOW()
     RETURNING id`,
    [EVENT_ID, studentId, belt, weight || null]
  );
  const regId = regRes.rows[0].id;
  if (paid) {
    const payIns = await fitflowPool.query(
      `INSERT INTO payments (id, organization_id, member_id, reference_month, type, expected_amount, paid_amount, due_date, status, payment_method, paid_at, notes, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, $3, 'event', $4, $4, NOW(), 'paid', 'cash', NOW(), 'Inscrição Evento: OPEM ITAPIPOCA', NOW(), NOW()) RETURNING id`,
      [ORG_ID, studentId, new Date().toISOString().substring(0, 7), FIRST_LOT_CENTS]
    );
    await fitflowPool.query(
      `UPDATE fit_event_registrations SET payment_id=$1, price_lot_id=$2, price_paid_cents=$3, status='confirmed', updated_at=NOW() WHERE id=$4`,
      [payIns.rows[0].id, FIRST_LOT_ID, FIRST_LOT_CENTS, regId]
    );
  }
  return regId;
}

async function main() {
  // Restaura Edson Medeiros (já existia com 1º lote pago)
  await fitflowPool.query(
    `UPDATE fit_event_registrations SET belt='Preta', weight=NULL, status='confirmed', price_lot_id=$1, price_paid_cents=$2, updated_at=NOW()
     WHERE event_id=$3 AND student_id=$4`,
    [FIRST_LOT_ID, FIRST_LOT_CENTS, EVENT_ID, EDSON_ID]
  );

  for (const a of FIXES) {
    const existing = await fitflowPool.query(
      `SELECT id FROM members WHERE organization_id=$1 AND lower(trim(name))=lower(trim($2)) LIMIT 1`,
      [ORG_ID, a.name]
    );
    const studentId = existing.rows[0]?.id || await createMember(a.name);
    await upsertReg(studentId, a.belt, a.weight, a.paid);
    console.log(`OK: ${a.name} -> ${studentId}`);
  }

  await fitflowPool.end();
}

main().catch((e) => { console.error(e); process.exit(1); });
