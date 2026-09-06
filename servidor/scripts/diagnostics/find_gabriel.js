import pg from 'pg';
import dotenv from 'dotenv';

dotenv.config();

const fitflowPool = new pg.Pool({
  connectionString: process.env.FITFLOW_DATABASE_URL
});

async function main() {
  try {
    console.log('--- find in users table ---');
    const userRes = await fitflowPool.query(
      "SELECT id, name, email, role, organization_id FROM users WHERE email ILIKE '%gabriel%'"
    );
    console.log(userRes.rows);

    console.log('--- find in members table ---');
    const memberRes = await fitflowPool.query(
      "SELECT id, name, email, payment_status, final_amount, status, organization_id FROM members WHERE email ILIKE '%gabriel%'"
    );
    console.log(memberRes.rows);
  } catch (err) {
    console.error(err);
  } finally {
    await fitflowPool.end();
  }
}

main();
