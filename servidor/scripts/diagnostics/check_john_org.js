import pg from 'pg';
import dotenv from 'dotenv';
import fs from 'fs';

dotenv.config({ path: new URL('../../.env', import.meta.url).pathname });

const { Pool } = pg;

const OUTPUT_FILE = '/home/dass/Desktop/fgaos/servidor/scratch/john_output.txt';

function log(msg) {
  fs.appendFileSync(OUTPUT_FILE, msg + '\n');
  console.log(msg);
}

const pool = new Pool({
  connectionString: process.env.FITFLOW_DATABASE_URL,
  max: 5,
  connectionTimeoutMillis: 5000,
});

async function main() {
  try {
    fs.writeFileSync(OUTPUT_FILE, '');
    log('Iniciando...');
    log('FITFLOW_DATABASE_URL: ' + process.env.FITFLOW_DATABASE_URL?.substring(0, 50) + '...');
    
    const users = await pool.query(
      "SELECT id, name, email, role, organization_id FROM users WHERE name ILIKE '%john%' OR email ILIKE '%john%' OR email ILIKE '%herison%'"
    );
    log('\n=== USUÁRIOS COM "JOHN/HERISON" ===');
    log(JSON.stringify(users.rows, null, 2));

    const orgs = await pool.query(
      "SELECT id, name, slug, ct_code, owner_name FROM organizations WHERE owner_name ILIKE '%john%' OR owner_name ILIKE '%herison%' OR name ILIKE '%john%'"
    );
    log('\n=== ORGANIZAÇÕES ===');
    log(JSON.stringify(orgs.rows, null, 2));

    if (users.rows.length > 0) {
      const userId = users.rows[0].id;
      const orgId = users.rows[0].organization_id;
      log('\n=== DADOS PARA IMPORTAÇÃO ===');
      log('User ID do John: ' + userId);
      log('Organization ID do John: ' + orgId);

      const currentMembers = await pool.query(
        'SELECT COUNT(*) as total FROM members WHERE organization_id = $1',
        [orgId]
      );
      log('Membros atuais: ' + currentMembers.rows[0].total);
    }

    await pool.end();
    log('Concluído.');
  } catch (err) {
    log('ERRO: ' + err.message);
    log('STACK: ' + err.stack);
    process.exit(1);
  }
}

main().catch(e => log('UNCAUGHT: ' + e.message));
