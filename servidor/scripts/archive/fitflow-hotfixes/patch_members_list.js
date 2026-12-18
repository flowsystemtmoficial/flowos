#!/usr/bin/env node
/**
 * Patch members:listByCTPaginated — search, pagination, role filter.
 * Usage on VPS: node patch_members_list.js /root/servidor_tcp/src/routes/fitflow_routes.js
 */
import fs from 'fs';

const filePath = process.argv[2] || '/root/servidor_tcp/src/routes/fitflow_routes.js';
const content = fs.readFileSync(filePath, 'utf8');

const oldBlock = `  // members:listByCTPaginated
  'members:listByCTPaginated': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) return { page: [] };

    const role = args.roleFilter || 'student';

    const result = await fitflowPool.query(
      \`SELECT * FROM members 
       WHERE organization_id = $1 
         AND $2 = ANY(roles)
       ORDER BY name ASC\`,
      [user.organization_id, role]
    );

    return {
      page: result.rows.map(r => {
        const conv = toConvex(r);
        conv.avatarUrl = r.photo_url;
        return conv;
      })
    };
  },`;

const newBlock = `  // members:listByCTPaginated
  'members:listByCTPaginated': async (req, args) => {
    const user = await getFitflowUser(req);
    if (!user || !user.organization_id) {
      return { page: [], isDone: true, continueCursor: null };
    }

    const search = String(args.search || '').trim();
    const roleFilter = args.roleFilter || null;
    const numItems = Math.min(Math.max(parseInt(args.paginationOpts?.numItems || 20, 10), 1), 100);
    const offset = Math.max(parseInt(args.paginationOpts?.cursor || '0', 10) || 0, 0);

    const conditions = ['organization_id = $1'];
    const params = [user.organization_id];
    let paramIdx = 2;

    if (roleFilter === 'student') {
      conditions.push(\`(roles::text[] && ARRAY['student','aluno']::text[])\`);
    } else if (roleFilter === 'instructor') {
      conditions.push(\`(roles::text[] && ARRAY['instructor','instrutor','professor']::text[])\`);
    } else if (roleFilter === 'admin') {
      conditions.push(\`'admin' = ANY(roles)\`);
    }

    if (search) {
      const pattern = \`%\${search}%\`;
      conditions.push(\`(
        name ILIKE $\${paramIdx}
        OR COALESCE(email, '') ILIKE $\${paramIdx}
        OR COALESCE(phone, '') ILIKE $\${paramIdx}
        OR COALESCE(whatsapp, '') ILIKE $\${paramIdx}
      )\`);
      params.push(pattern);
      paramIdx++;
    }

    const whereClause = conditions.join(' AND ');
    const limitIdx = paramIdx;
    const offsetIdx = paramIdx + 1;

    const result = await fitflowPool.query(
      \`SELECT * FROM members
       WHERE \${whereClause}
       ORDER BY name ASC
       LIMIT $\${limitIdx} OFFSET $\${offsetIdx}\`,
      [...params, numItems + 1, offset]
    );

    const hasMore = result.rows.length > numItems;
    const pageRows = hasMore ? result.rows.slice(0, numItems) : result.rows;

    return {
      page: pageRows.map(r => {
        const conv = toConvex(r);
        conv.avatarUrl = r.photo_url;
        conv.paymentStatus = r.payment_status || 'pending';
        conv.partnershipApprovalStatus = r.partnership_approval_status || 'none';
        return conv;
      }),
      continueCursor: hasMore ? String(offset + numItems) : null,
      isDone: !hasMore,
    };
  },`;

if (!content.includes(oldBlock)) {
  if (content.includes("'members:listByCTPaginated'") && content.includes('roleFilter || null')) {
    console.log('Already patched.');
    process.exit(0);
  }
  console.error('Old block not found — manual patch required.');
  process.exit(1);
}

fs.writeFileSync(filePath, content.replace(oldBlock, newBlock));
console.log('Patched members:listByCTPaginated');
