#!/usr/bin/env node
/**
 * Corrige events:addRegistrationByAdmin para criar membros na org OPEM
 * em eventos OPEN ITAPIPOCA (não na org do CT anfitrião).
 */
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const target = process.argv[2] || path.resolve(__dirname, '../../src/routes/fitflow_routes.js');

let src = fs.readFileSync(target, 'utf8');

if (src.includes('resolveMemberOrgForEvent')) {
  console.log('[skip] patch já aplicado');
  process.exit(0);
}

const helpers = `
function isOpemEventTitle(title) {
  const normalized = String(title || '').toUpperCase();
  return normalized.includes('OPEN ITAPIPOCA') || normalized.includes('OPEM ITAPIPOCA');
}

async function resolveMemberOrgForEvent(eventRow) {
  if (isOpemEventTitle(eventRow?.title)) {
    return resolveOpemMemberOrg();
  }
  const orgRes = await fitflowPool.query(
    'SELECT id, name, subdomain, slug FROM organizations WHERE id = $1 LIMIT 1',
    [eventRow.organization_id]
  );
  if (orgRes.rows.length === 0) {
    throw new Error('Organização do evento não encontrada.');
  }
  return orgRes.rows[0];
}
`;

if (!src.includes('async function resolveOpemMemberOrg()')) {
  console.error('[fail] resolveOpemMemberOrg não encontrado');
  process.exit(1);
}

src = src.replace(
  "throw new Error('Organização OPEN ITAPIPOCA não configurada. Defina OPEM_ORGANIZATION_SLUG no servidor.');\n}\n\nfunction mapPriceLotRow",
  `throw new Error('Organização OPEN ITAPIPOCA não configurada. Defina OPEM_ORGANIZATION_SLUG no servidor.');\n}\n${helpers}\nfunction mapPriceLotRow`
);

const oldEventCheck = `    const eventCheck = await fitflowPool.query(
      \`SELECT id FROM fit_events WHERE id = $1 AND organization_id = $2 LIMIT 1\`,
      [eventId, user.organization_id]
    );
    if (eventCheck.rows.length === 0) throw new Error('Evento não encontrado ou não pertence a esta organização.');

    // Gera photo_url se imageStorageId for enviado`;

const newEventCheck = `    const eventCheck = await fitflowPool.query(
      \`SELECT id, title, organization_id FROM fit_events WHERE id = $1 AND organization_id = $2 LIMIT 1\`,
      [eventId, user.organization_id]
    );
    if (eventCheck.rows.length === 0) throw new Error('Evento não encontrado ou não pertence a esta organização.');

    const eventRow = eventCheck.rows[0];
    const memberOrg = await resolveMemberOrgForEvent(eventRow);
    const memberOrgId = memberOrg.id;

    // Gera photo_url se imageStorageId for enviado`;

if (!src.includes(oldEventCheck)) {
  console.error('[fail] bloco eventCheck não encontrado');
  process.exit(1);
}
src = src.replace(oldEventCheck, newEventCheck);

src = src.replace(
  '[emailNorm, user.organization_id]\n      );\n      if (memberRes.rows.length > 0) {\n        studentId = memberRes.rows[0].id;\n        await fitflowPool.query(\n          `UPDATE members SET name = $1, phone = COALESCE($2, phone), whatsapp = COALESCE($2, whatsapp),\n           photo_url = COALESCE($3, photo_url), updated_at = NOW() WHERE id = $4`,\n          [nome.trim(), telefone?.trim() || null, photoUrl, studentId]\n        );\n      }\n    }\n\n    if (!studentId) {\n      const newMemberRes = await fitflowPool.query(\n        `INSERT INTO members\n         (id, organization_id, name, email, phone, whatsapp, enrollment_date, status, roles, modalities, payment_status, final_amount, photo_url, created_at, updated_at)\n         VALUES (uuid_generate_v4(), $1, $2, $3, $4, $4, NOW(), \'active\', $5, \'[]\', \'paid\', 0, $6, NOW(), NOW())\n         RETURNING id`,\n        [user.organization_id, nome.trim(), emailNorm, telefone?.trim() || null, [\'student\'], photoUrl]',
  '[emailNorm, memberOrgId]\n      );\n      if (memberRes.rows.length > 0) {\n        studentId = memberRes.rows[0].id;\n        await fitflowPool.query(\n          `UPDATE members SET name = $1, phone = COALESCE($2, phone), whatsapp = COALESCE($2, whatsapp),\n           photo_url = COALESCE($3, photo_url), updated_at = NOW() WHERE id = $4`,\n          [nome.trim(), telefone?.trim() || null, photoUrl, studentId]\n        );\n      }\n    }\n\n    if (!studentId) {\n      const newMemberRes = await fitflowPool.query(\n        `INSERT INTO members\n         (id, organization_id, name, email, phone, whatsapp, enrollment_date, status, roles, modalities, payment_status, final_amount, photo_url, created_at, updated_at)\n         VALUES (uuid_generate_v4(), $1, $2, $3, $4, $4, NOW(), \'active\', $5, \'[]\', \'paid\', 0, $6, NOW(), NOW())\n         RETURNING id`,\n        [memberOrgId, nome.trim(), emailNorm, telefone?.trim() || null, [\'student\'], photoUrl]'
);

if (!src.includes('memberOrgId')) {
  console.error('[fail] substituição memberOrgId não aplicada');
  process.exit(1);
}

fs.writeFileSync(target, src);
console.log('[ok] patch_opem_admin_registration aplicado em', target);
