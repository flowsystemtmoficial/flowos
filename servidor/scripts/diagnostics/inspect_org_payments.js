import pg from 'pg';
import dotenv from 'dotenv';

dotenv.config();

const fitflowPool = new pg.Pool({
  connectionString: process.env.FITFLOW_DATABASE_URL
});

async function main() {
  try {
    console.log('--- inspect all payments ---');
    const res = await fitflowPool.query(
      "SELECT id, member_id, organization_id, status, expected_amount, paid_amount, due_date FROM payments"
    );
    console.log(res.rows);
  } catch (err) {
    console.error(err);
  } finally {
    await fitflowPool.end();
  }
}

main();
