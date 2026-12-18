#!/usr/bin/env node
/**
 * Aplica mutations de parceria em fitflow_routes.js (idempotente).
 * Uso: node patch_partnership_mutations.js [caminho/fitflow_routes.js]
 */
const fs = require('fs');
const path = process.argv[2] || '/root/servidor_tcp/src/routes/fitflow_routes.js';

if (!fs.existsSync(path)) {
  console.error('Arquivo não encontrado:', path);
  process.exit(1);
}

let src = fs.readFileSync(path, 'utf8');
let changed = false;

function already(label, marker) {
  if (src.includes(marker)) {
    console.log(`[skip] ${label}`);
    return true;
  }
  return false;
}

function replaceOnce(label, from, to, skipMarker) {
  if (skipMarker && already(label, skipMarker)) return;
  if (!skipMarker && already(label, to.trim().slice(0, 50))) return;
  if (!src.includes(from)) {
    console.error(`[fail] ${label}: anchor not found`);
    process.exit(1);
  }
  src = src.replace(from, to);
  changed = true;
  console.log(`[ok] ${label}`);
}

if (!already('ALTER partnership column', "ADD COLUMN IF NOT EXISTS partnership_approval_status VARCHAR")) {
  const alterAnchor = `fitflowPool.query('ALTER TABLE payments ADD COLUMN IF NOT EXISTS mercadopago_ticket_url TEXT').catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna mercadopago_ticket_url em payments:', err.message);
});`;
  if (!src.includes(alterAnchor)) {
    console.error('[fail] ALTER anchor not found');
    process.exit(1);
  }
  src = src.replace(
    alterAnchor,
    `${alterAnchor}

fitflowPool.query(
  "ALTER TABLE members ADD COLUMN IF NOT EXISTS partnership_approval_status VARCHAR(20) DEFAULT 'none'"
).catch(err => {
  console.error('[FitFlow Server] Erro ao garantir coluna partnership_approval_status em members:', err.message);
});`
  );
  changed = true;
  console.log('[ok] ALTER partnership column');
}

replaceOnce(
  'syncMemberPaymentStatus partnership guard',
  `async function syncMemberPaymentStatus(memberId) {
  try {
    // 1. Busca se há faturas não pagas (atrasadas ou pendentes) no banco`,
  `async function syncMemberPaymentStatus(memberId) {
  try {
    const memberRes = await fitflowPool.query(
      'SELECT partnership_approval_status FROM members WHERE id = $1 LIMIT 1',
      [memberId]
    );
    if (memberRes.rows[0]?.partnership_approval_status === 'approved') {
      await fitflowPool.query(
        \`UPDATE members
         SET payment_status = 'paid', final_amount = 0, updated_at = NOW()
         WHERE id = $1\`,
        [memberId]
      );
      return;
    }

    // 1. Busca se há faturas não pagas (atrasadas ou pendentes) no banco`
,
  'memberRes.rows[0]?.partnership_approval_status'
);

const helpers = `
async function assertMemberInOrg(memberId, organizationId) {
  const res = await fitflowPool.query(
    'SELECT id, partnership_approval_status FROM members WHERE id = $1 AND organization_id = $2 LIMIT 1',
    [memberId, organizationId]
  );
  if (res.rows.length === 0) throw new Error('Membro não encontrado.');
  return res.rows[0];
}

async function applyPartnershipApproved(memberId, organizationId) {
  await fitflowPool.query(
    \`UPDATE members
     SET partnership_approval_status = 'approved',
         payment_status = 'paid',
         final_amount = 0,
         updated_at = NOW()
     WHERE id = $1 AND organization_id = $2\`,
    [memberId, organizationId]
  );

  await fitflowPool.query(
    \`UPDATE payments
     SET status = 'paid',
         paid_amount = 0,
         payment_method = 'partnership',
         paid_at = NOW(),
         notes = COALESCE(notes, '') || ' [Parceria]',
         updated_at = NOW()
     WHERE member_id = $1
       AND organization_id = $2
       AND status IN ('pending', 'late')
       AND type = 'monthly'\`,
    [memberId, organizationId]
  );
}

async function clearPartnership(memberId, organizationId, status = 'none') {
  await fitflowPool.query(
    \`UPDATE members
     SET partnership_approval_status = $1, updated_at = NOW()
     WHERE id = $2 AND organization_id = $3\`,
    [status, memberId, organizationId]
  );
  await syncMemberPaymentStatus(memberId);
}
`;

if (!already('partnership helpers', 'async function assertMemberInOrg')) {
  if (!src.includes('async function resolveOpemEvent()')) {
    console.error('[fail] resolveOpemEvent anchor not found');
    process.exit(1);
  }
  src = src.replace('async function resolveOpemEvent()', `${helpers}\nasync function resolveOpemEvent()`);
  changed = true;
  console.log('[ok] partnership helpers');
}

const createStudentArgsVariants = [
  `const { name, email, phone, cpf, birthDate, planId, categoryId, notes, roles, imageStorageId, whatsapp, modalities, password, createAppAccess } = args;`,
  `const { name, email, phone, cpf, birthDate, planId, categoryId, notes, roles, imageStorageId, whatsapp, modalities } = args;`,
];

if (!already('createStudent isPartnership', 'isPartnership } = args')) {
  let patched = false;
  for (const line of createStudentArgsVariants) {
    if (src.includes(line)) {
      src = src.replace(line, line.replace('} = args;', ', isPartnership } = args;'));
      patched = true;
      changed = true;
      console.log('[ok] createStudent isPartnership');
      break;
    }
  }
  if (!patched) {
    console.error('[fail] createStudent args anchor not found');
    process.exit(1);
  }
}

replaceOnce(
  'createStudent apply partnership',
  `    const memberId = insertRes.rows[0].id;
    await syncMemberPaymentStatus(memberId);`,
  `    const memberId = insertRes.rows[0].id;
    if (isPartnership === true) {
      await applyPartnershipApproved(memberId, user.organization_id);
    } else {
      await syncMemberPaymentStatus(memberId);
    }`
);

const mutations = `
  // members:convertToPartnership — converte membro para parceria (isento)
  'members:convertToPartnership': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { studentId } = args;
    if (!studentId) throw new Error('ID do membro é obrigatório.');

    await assertMemberInOrg(studentId, user.organization_id);
    await applyPartnershipApproved(studentId, user.organization_id);

    return { success: true };
  },

  // members:approvePartnership — aprova solicitação de parceria pendente
  'members:approvePartnership': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { studentId } = args;
    if (!studentId) throw new Error('ID do membro é obrigatório.');

    const member = await assertMemberInOrg(studentId, user.organization_id);
    if (member.partnership_approval_status !== 'pending') {
      throw new Error('Este membro não possui parceria pendente de aprovação.');
    }

    await applyPartnershipApproved(studentId, user.organization_id);
    return { success: true };
  },

  // members:rejectPartnership — rejeita ou remove parceria
  'members:rejectPartnership': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) throw new Error('Não autorizado.');

    const { studentId } = args;
    if (!studentId) throw new Error('ID do membro é obrigatório.');

    const member = await assertMemberInOrg(studentId, user.organization_id);
    const nextStatus = member.partnership_approval_status === 'pending' ? 'rejected' : 'none';
    await clearPartnership(studentId, user.organization_id, nextStatus);

    return { success: true };
  },

`;

if (!already('partnership mutations', "'members:convertToPartnership'")) {
  const anchor = `  // notifications:markAllAsRead`;
  if (!src.includes(anchor)) {
    console.error('[fail] notifications anchor not found');
    process.exit(1);
  }
  src = src.replace(anchor, `${mutations}${anchor}`);
  changed = true;
  console.log('[ok] partnership mutations');
}

if (changed) {
  fs.writeFileSync(path, src);
  console.log('Patch aplicado em', path);
} else {
  console.log('Nenhuma alteração necessária.');
}
