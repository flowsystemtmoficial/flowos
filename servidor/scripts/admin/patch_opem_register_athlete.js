#!/usr/bin/env node
/**
 * Corrige casts SQL em events:registerAthlete (erro "could not determine data type of parameter $3").
 */
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const target = process.argv[2] || path.resolve(__dirname, '../../src/routes/fitflow_routes.js');

let src = fs.readFileSync(target, 'utf8');

if (src.includes('$3::text IS NOT NULL AND $3::text <> \'\'')) {
  console.log('[skip] patch já aplicado');
  process.exit(0);
}

const oldBlock = `    if (memberRes.rows.length === 0) {
      console.log(\`[FitFlow Server] Criando novo aluno para o e-mail: \${email}\`);
      const birthDateValue = dataNascimento ? new Date(dataNascimento) : null;
      const newMemberRes = await fitflowPool.query(
        \`INSERT INTO members 
         (id, organization_id, name, email, phone, whatsapp, enrollment_date, status, roles, modalities, payment_status, final_amount, photo_url, birth_date, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, $4, NOW(), 'active', $5, '[]', 'paid', 0, $6, $7, NOW(), NOW())
         RETURNING id\`,
        [memberOrgId, nome, email, telefone || null, ['student'], photoUrl || null, birthDateValue]
      );
      studentId = newMemberRes.rows[0].id;
    } else {
      studentId = memberRes.rows[0].id;
      const birthDateValue = dataNascimento ? new Date(dataNascimento) : null;
      // Atualiza o nome, telefone e foto se houver alteração/fornecido
      await fitflowPool.query(
        \`UPDATE members
         SET name = $1,
             phone = COALESCE($2, phone),
             whatsapp = COALESCE($2, whatsapp),
             photo_url = CASE WHEN $3 IS NOT NULL AND $3 <> '' THEN $3 ELSE photo_url END,
             birth_date = COALESCE($4, birth_date),
             updated_at = NOW()
         WHERE id = $5\`,
        [nome, telefone || null, photoUrl || null, birthDateValue, studentId]
      );
    }

    // 3. Registrar a inscrição em fit_event_registrations
    const regRes = await fitflowPool.query(
      \`INSERT INTO fit_event_registrations 
       (id, event_id, student_id, status, belt, academy, weight, modality, notes, price_lot_id, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, 'pending', $3, $4, $5, $6, $7, $8, NOW(), NOW())
       ON CONFLICT (event_id, student_id) 
       DO UPDATE SET 
         belt = EXCLUDED.belt, 
         academy = EXCLUDED.academy, 
         weight = EXCLUDED.weight, 
         modality = EXCLUDED.modality, 
         notes = EXCLUDED.notes,
         price_lot_id = COALESCE(fit_event_registrations.price_lot_id, EXCLUDED.price_lot_id),
         updated_at = NOW()
       RETURNING id, payment_id, status, price_lot_id\`,
      [eventId, studentId, faixa || null, academia || null, peso || null, modalidade || null, observacoes || null, activeLot?._id || null]
    );`;

const newBlock = `    if (memberRes.rows.length === 0) {
      console.log(\`[FitFlow Server] Criando novo aluno para o e-mail: \${emailNorm}\`);
      const birthDateValue = parseFitflowBirthDate(dataNascimento);
      const newMemberRes = await fitflowPool.query(
        \`INSERT INTO members 
         (id, organization_id, name, email, phone, whatsapp, enrollment_date, status, roles, modalities, payment_status, final_amount, photo_url, birth_date, created_at, updated_at)
         VALUES (uuid_generate_v4(), $1, $2, $3, $4, $4, NOW(), 'active', $5::text[], $6::jsonb, 'paid', 0, $7, $8::date, NOW(), NOW())
         RETURNING id\`,
        [memberOrgId, nome, emailNorm, telefone || null, ['student'], '[]', photoUrl || null, birthDateValue]
      );
      studentId = newMemberRes.rows[0].id;
    } else {
      studentId = memberRes.rows[0].id;
      const birthDateValue = parseFitflowBirthDate(dataNascimento);
      await fitflowPool.query(
        \`UPDATE members
         SET name = $1,
             phone = COALESCE($2, phone),
             whatsapp = COALESCE($2, whatsapp),
             photo_url = CASE WHEN $3::text IS NOT NULL AND $3::text <> '' THEN $3::text ELSE photo_url END,
             birth_date = COALESCE($4::date, birth_date),
             updated_at = NOW()
         WHERE id = $5\`,
        [nome, telefone || null, photoUrl || null, birthDateValue, studentId]
      );
    }

    // 3. Registrar a inscrição em fit_event_registrations
    const regRes = await fitflowPool.query(
      \`INSERT INTO fit_event_registrations 
       (id, event_id, student_id, status, belt, academy, weight, modality, notes, price_lot_id, created_at, updated_at)
       VALUES (uuid_generate_v4(), $1, $2, 'pending', $3::text, $4::text, $5::text, $6::text, $7::text, $8::uuid, NOW(), NOW())
       ON CONFLICT (event_id, student_id) 
       DO UPDATE SET 
         belt = EXCLUDED.belt, 
         academy = EXCLUDED.academy, 
         weight = EXCLUDED.weight, 
         modality = EXCLUDED.modality, 
         notes = EXCLUDED.notes,
         price_lot_id = COALESCE(fit_event_registrations.price_lot_id, EXCLUDED.price_lot_id),
         updated_at = NOW()
       RETURNING id, payment_id, status, price_lot_id\`,
      [eventId, studentId, faixa || null, academia || null, peso || null, modalidade || null, observacoes || null, activeLot?._id || null]
    );`;

if (!src.includes(oldBlock)) {
  console.error('[fail] bloco events:registerAthlete não encontrado (código já diferente?)');
  process.exit(1);
}

src = src.replace(oldBlock, newBlock);
fs.writeFileSync(target, src);
console.log('[ok] patch_opem_register_athlete aplicado em', target);
