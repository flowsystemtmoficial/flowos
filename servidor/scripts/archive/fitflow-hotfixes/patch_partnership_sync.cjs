#!/usr/bin/env node
const fs = require('fs');
const path = '/root/servidor_tcp/src/routes/fitflow_routes.js';
let src = fs.readFileSync(path, 'utf8');
let changed = false;

if (!src.includes('partnership_approval_status VARCHAR')) {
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
} else {
  console.log('[skip] ALTER partnership column');
}

const syncFrom = `async function syncMemberPaymentStatus(memberId) {
  try {
    // 1. Busca se há faturas não pagas (atrasadas ou pendentes) no banco`;

const syncTo = `async function syncMemberPaymentStatus(memberId) {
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

    // 1. Busca se há faturas não pagas (atrasadas ou pendentes) no banco`;

if (!src.includes('memberRes.rows[0]?.partnership_approval_status')) {
  if (!src.includes(syncFrom)) {
    console.error('[fail] sync anchor not found');
    process.exit(1);
  }
  src = src.replace(syncFrom, syncTo);
  changed = true;
  console.log('[ok] syncMemberPaymentStatus partnership guard');
} else {
  console.log('[skip] syncMemberPaymentStatus partnership guard');
}

if (changed) {
  fs.writeFileSync(path, src);
  console.log('Patch aplicado.');
} else {
  console.log('Nenhuma alteração necessária.');
}
