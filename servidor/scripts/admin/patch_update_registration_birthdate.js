#!/usr/bin/env node
/**
 * Adiciona suporte a birthDate em events:updateRegistrationByAdmin.
 */
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const target = process.argv[2] || path.resolve(__dirname, '../../src/routes/fitflow_routes.js');

let src = fs.readFileSync(target, 'utf8');

if (src.includes('birthDate !== undefined') && src.includes('events:updateRegistrationByAdmin')) {
  const marker = `'events:updateRegistrationByAdmin':`;
  const start = src.indexOf(marker);
  const end = src.indexOf("'events:savePriceLot'", start);
  const block = src.slice(start, end);
  if (block.includes('birth_date = CASE WHEN $3::boolean')) {
    console.log('[skip] patch já aplicado');
    process.exit(0);
  }
}

const oldBlock = `    const { registrationId, status, belt, academy, weight, modality, notes, imageStorageId } = args;
    if (!registrationId) throw new Error('ID da inscrição é obrigatório.');
    if (!status) throw new Error('Status da inscrição é obrigatório.');

    // 1. Verifica se a inscrição pertence a um evento da organização do admin e pega o student_id
    const regCheck = await fitflowPool.query(
      \`SELECT r.id, r.student_id FROM fit_event_registrations r
       JOIN fit_events e ON r.event_id = e.id
       JOIN members m ON r.student_id = m.id
       WHERE r.id = $1 AND e.organization_id = $2 LIMIT 1\`,
      [registrationId, user.organization_id]
    );
    if (regCheck.rows.length === 0) throw new Error('Inscrição não encontrada ou não pertence a esta organização.');

    const studentId = regCheck.rows[0].student_id;

    // 2. Atualiza a inscrição
    await fitflowPool.query(
      \`UPDATE fit_event_registrations 
       SET status = $1, belt = $2, academy = $3, weight = $4, modality = $5, notes = $6, updated_at = NOW()
       WHERE id = $7\`,
      [status, belt || null, academy || null, weight || null, modality || null, notes || null, registrationId]
    );

    // 3. Se imageStorageId for enviado, atualiza o photo_url na tabela members
    if (imageStorageId !== undefined) {
      let photoUrl = null;
      if (imageStorageId) {
        const host = req.headers.host || 'localhost:4000';
        const protocol = req.headers['x-forwarded-proto'] || req.protocol || 'http';
        const isProd = host.includes('api.fgaos.com.br');
        const finalProtocol = isProd ? 'https' : protocol;
        const baseUrl = \`\${finalProtocol}://\${host}\`;
        photoUrl = \`\${baseUrl}/uploads/\${imageStorageId}\`;
      }
      const memberUpdate = await fitflowPool.query(
        \`UPDATE members SET photo_url = $1, updated_at = NOW()
         WHERE id = $2
         RETURNING id\`,
        [photoUrl, studentId]
      );
      if (memberUpdate.rowCount === 0) {
        throw new Error('Não foi possível atualizar a foto do atleta vinculado à inscrição.');
      }
    }

    return { success: true };
  },`;

const newBlock = `    const { registrationId, status, belt, academy, weight, modality, notes, imageStorageId, birthDate } = args;
    if (!registrationId) throw new Error('ID da inscrição é obrigatório.');
    if (!status) throw new Error('Status da inscrição é obrigatório.');

    // 1. Verifica se a inscrição pertence a um evento da organização do admin e pega o student_id
    const regCheck = await fitflowPool.query(
      \`SELECT r.id, r.student_id FROM fit_event_registrations r
       JOIN fit_events e ON r.event_id = e.id
       JOIN members m ON r.student_id = m.id
       WHERE r.id = $1 AND e.organization_id = $2 LIMIT 1\`,
      [registrationId, user.organization_id]
    );
    if (regCheck.rows.length === 0) throw new Error('Inscrição não encontrada ou não pertence a esta organização.');

    const studentId = regCheck.rows[0].student_id;

    // 2. Atualiza a inscrição
    await fitflowPool.query(
      \`UPDATE fit_event_registrations 
       SET status = $1, belt = $2, academy = $3, weight = $4, modality = $5, notes = $6, updated_at = NOW()
       WHERE id = $7\`,
      [status, belt || null, academy || null, weight || null, modality || null, notes || null, registrationId]
    );

    // 3. Atualiza dados do membro vinculado (foto e/ou data de nascimento)
    if (imageStorageId !== undefined || birthDate !== undefined) {
      let photoUrl;
      if (imageStorageId !== undefined) {
        photoUrl = null;
        if (imageStorageId) {
          const host = req.headers.host || 'localhost:4000';
          const protocol = req.headers['x-forwarded-proto'] || req.protocol || 'http';
          const isProd = host.includes('api.fgaos.com.br');
          const finalProtocol = isProd ? 'https' : protocol;
          const baseUrl = \`\${finalProtocol}://\${host}\`;
          photoUrl = \`\${baseUrl}/uploads/\${imageStorageId}\`;
        }
      }

      const birthDateValue = birthDate !== undefined
        ? (birthDate ? parseFitflowBirthDate(birthDate) : null)
        : undefined;

      const memberUpdate = await fitflowPool.query(
        \`UPDATE members
         SET photo_url = CASE WHEN $1::boolean THEN $2::text ELSE photo_url END,
             birth_date = CASE WHEN $3::boolean THEN $4::date ELSE birth_date END,
             updated_at = NOW()
         WHERE id = $5
         RETURNING id\`,
        [
          imageStorageId !== undefined,
          photoUrl ?? null,
          birthDate !== undefined,
          birthDateValue,
          studentId,
        ]
      );
      if (memberUpdate.rowCount === 0) {
        throw new Error('Não foi possível atualizar os dados do atleta vinculado à inscrição.');
      }
    }

    return { success: true };
  },`;

if (!src.includes(oldBlock)) {
  console.error('[fail] bloco events:updateRegistrationByAdmin não encontrado');
  process.exit(1);
}

src = src.replace(oldBlock, newBlock);
fs.writeFileSync(target, src);
console.log('[ok] patch_update_registration_birthdate aplicado em', target);
