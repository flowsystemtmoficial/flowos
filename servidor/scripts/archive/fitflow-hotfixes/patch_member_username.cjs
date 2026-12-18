#!/usr/bin/env node
const fs = require('fs');
const path = '/root/servidor_tcp/src/routes/fitflow_routes.js';
let src = fs.readFileSync(path, 'utf8');

if (src.includes('result.hasAppAccess')) {
  console.log('[skip] username already in getStudentById');
  process.exit(0);
}

const from = `    result.partnershipApprovalStatus = member.partnership_approval_status || 'none';

    return result;`;

const to = `    result.partnershipApprovalStatus = member.partnership_approval_status || 'none';

    let username = '';
    if (member.email) {
      const normalizedEmail = String(member.email).toLowerCase().trim();
      const userRes = await fitflowPool.query(
        'SELECT username FROM users WHERE email = $1 AND organization_id = $2 LIMIT 1',
        [normalizedEmail, user.organization_id]
      );
      username = userRes.rows[0]?.username || '';

      if (!username) {
        try {
          const authRes = await pool.query(
            'SELECT username FROM auth_users WHERE email = $1 LIMIT 1',
            [normalizedEmail]
          );
          username = authRes.rows[0]?.username || '';
        } catch (_) {}
      }
    }
    result.username = username;
    result.hasAppAccess = Boolean(username);

    return result;`;

if (!src.includes(from)) {
  console.error('[fail] anchor not found');
  process.exit(1);
}

fs.writeFileSync(path, src.replace(from, to));
console.log('[ok] username patch applied');
