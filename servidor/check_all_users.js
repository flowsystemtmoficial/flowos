import pg from 'pg';
import dotenv from 'dotenv';

dotenv.config();

const fitflowPool = new pg.Pool({
  connectionString: process.env.FITFLOW_DATABASE_URL
});

const guardianPool = new pg.Pool({
  connectionString: process.env.GUARDIAN_DATABASE_URL
});

async function main() {
  try {
    console.log('--- db_fitflow.users ---');
    const ffUsers = await fitflowPool.query('SELECT id, name, email, photo_url, role, organization_id FROM users');
    console.log(ffUsers.rows);

    console.log('--- db_fitflow.members ---');
    const ffMembers = await fitflowPool.query('SELECT id, name, email, photo_url FROM members');
    console.log(ffMembers.rows);

    console.log('--- db_guardian.auth_users ---');
    const gUsers = await guardianPool.query('SELECT id, name, email, role FROM auth_users');
    console.log(gUsers.rows);
  } catch (err) {
    console.error(err);
  } finally {
    await fitflowPool.end();
    await guardianPool.end();
  }
}

main();
