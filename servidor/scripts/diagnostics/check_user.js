import pg from 'pg';
import dotenv from 'dotenv';

dotenv.config();

const pool = new pg.Pool({
  connectionString: process.env.FITFLOW_DATABASE_URL || 'postgresql://postgres:postgres@localhost:5432/db_fitflow'
});

async function main() {
  try {
    console.log('Querying database for admin@example.com...');
    const userRes = await pool.query('SELECT id, name, email, photo_url FROM users WHERE email = $1', ['admin@example.com']);
    console.log('--- USER IN users TABLE ---');
    console.log(userRes.rows);

    const memberRes = await pool.query('SELECT id, name, email, photo_url FROM members WHERE email = $1', ['admin@example.com']);
    console.log('--- MEMBER IN members TABLE ---');
    console.log(memberRes.rows);
  } catch (err) {
    console.error(err);
  } finally {
    await pool.end();
  }
}

main();
