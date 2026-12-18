#!/usr/bin/env node
/**
 * Adiciona sponsors:listForTv e cts:getPublicById ao fitflow_routes.js (idempotente).
 */
const fs = require('fs');
const path = require('path');

const routesPath = path.join(__dirname, '../../src/routes/fitflow_routes.js');
let src = fs.readFileSync(routesPath, 'utf8');

if (src.includes("'sponsors:listForTv'")) {
  console.log('Handlers já presentes — nada a fazer.');
  process.exit(0);
}

const marker = "  // sponsorPlans:list — planos de patrocínio";
const block = `  // sponsors:listForTv — patrocinadores públicos para telão (TV)
  'sponsors:listForTv': async (req, args) => {
    let orgId = args.ctId || null;
    const slug = args.subdomain || args.slug;
    if (!orgId && slug) {
      const orgRes = await fitflowPool.query(
        'SELECT id FROM organizations WHERE subdomain = $1 OR slug = $1 LIMIT 1',
        [String(slug).trim().toLowerCase()]
      );
      orgId = orgRes.rows[0]?.id ?? null;
    }
    if (!orgId) return [];

    const result = await fitflowPool.query(
      \`SELECT * FROM sponsors
       WHERE organization_id = $1 AND status = 'active' AND show_on_tv = true
       ORDER BY display_order ASC, name ASC\`,
      [orgId]
    );
    return result.rows.map(r => toConvex(r));
  },

  // cts:getPublicById — dados públicos mínimos do CT (telão, loja, site)
  'cts:getPublicById': async (req, args) => {
    const { ctId } = args;
    if (!ctId) return null;
    const res = await fitflowPool.query(
      \`SELECT id, name, slug, subdomain, logo_url, instagram, address, status
       FROM organizations WHERE id = $1 LIMIT 1\`,
      [ctId]
    );
    if (!res.rows.length) return null;
    return toConvex(res.rows[0]);
  },

`;

if (!src.includes(marker)) {
  console.error('Marcador não encontrado em fitflow_routes.js');
  process.exit(1);
}

src = src.replace(marker, block + marker);
fs.writeFileSync(routesPath, src);
console.log('Patch aplicado com sucesso.');
