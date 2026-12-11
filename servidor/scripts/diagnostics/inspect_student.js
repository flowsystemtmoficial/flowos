import pg from 'pg';
import dotenv from 'dotenv';

dotenv.config();

const fitflowPool = new pg.Pool({
  connectionString: process.env.FITFLOW_DATABASE_URL
});

async function main() {
  try {
    console.log('--- inspect student members table ---');
    const memberRes = await fitflowPool.query(
      "SELECT id, name, email, payment_status, final_amount, due_day, status FROM members WHERE email = 'student@example.com'"
    );
    console.log(memberRes.rows);

    if (memberRes.rows.length > 0) {
      const memberId = memberRes.rows[0].id;
      console.log('--- inspect student payments table ---');
      const paymentsRes = await fitflowPool.query(
        "SELECT id, status, expected_amount, paid_amount, due_date FROM payments WHERE member_id = $1",
        [memberId]
      );
      console.log(paymentsRes.rows);
    }
  } catch (err) {
    console.error(err);
  } finally {
    await fitflowPool.end();
  }
}

main();
