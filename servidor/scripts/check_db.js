import pg from 'pg';
import dotenv from 'dotenv';
import path from 'path';
import { fileURLToPath } from 'url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

// Load the .env from servidor directory
dotenv.config({ path: '/home/dass/Desktop/fgaos/servidor/.env' });

const { Pool } = pg;

const globalPool = new Pool({
  connectionString: process.env.GUARDIAN_DATABASE_URL,
});

const fitflowPool = new Pool({
  connectionString: process.env.FITFLOW_DATABASE_URL,
});

async function main() {
  try {
    console.log('--- GLOBAL USERS (auth_users) ---');
    const globalRes = await globalPool.query('SELECT id, email, role, app, active FROM auth_users');
    console.table(globalRes.rows);

    console.log('--- FITFLOW ORGANIZATIONS ---');
    const orgRes = await fitflowPool.query('SELECT id, name, slug, subdomain, ct_code FROM organizations');
    console.table(orgRes.rows);

    console.log('--- FITFLOW USERS (users) ---');
    const localUsersRes = await fitflowPool.query('SELECT id, name, email, role, organization_id FROM users');
    console.table(localUsersRes.rows);

    console.log('--- FITFLOW MEMBERS (members) ---');
    const membersRes = await fitflowPool.query('SELECT id, name, email, roles, organization_id FROM members');
    console.table(membersRes.rows);

  } catch (err) {
    console.error('Error during DB inspection:', err);
  } finally {
    await globalPool.end();
    await fitflowPool.end();
  }
}

main();
