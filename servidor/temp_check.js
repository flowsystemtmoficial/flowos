import pg from 'pg';
import dotenv from 'dotenv';

dotenv.config();

// Guardian Database
const pool = new pg.Pool({
  connectionString: process.env.GUARDIAN_DATABASE_URL
});

// Fitflow Database
const fitflowPool = new pg.Pool({
  connectionString: process.env.FITFLOW_DATABASE_URL
});

async function main() {
  try {
    console.log('List of users in db_guardian.auth_users:');
    const authRes = await pool.query('SELECT id, email, photo_url FROM auth_users LIMIT 10');
    console.log(authRes.rows);

    console.log('List of users in db_fitflow.users:');
    const userRes = await fitflowPool.query('SELECT id, name, email, photo_url FROM users LIMIT 10');
    console.log(userRes.rows);

    console.log('List of members in db_fitflow.members:');
    const memberRes = await fitflowPool.query('SELECT id, name, email, photo_url FROM members LIMIT 10');
    console.log(memberRes.rows);
  } catch (err) {
    console.error(err);
  } finally {
    await pool.end();
    await fitflowPool.end();
  }
}

main();
