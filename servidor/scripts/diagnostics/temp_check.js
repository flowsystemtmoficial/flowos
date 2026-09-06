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
    console.log('List of organizations in db_fitflow:');
    const res = await fitflowPool.query('SELECT id, name, subdomain, app_name FROM organizations');
    console.log(res.rows);
  } catch (err) {
    console.error(err);
  } finally {
    await pool.end();
    await fitflowPool.end();
  }
}

main();
