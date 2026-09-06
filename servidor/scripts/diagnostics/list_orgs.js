import pg from 'pg';
import dotenv from 'dotenv';

dotenv.config();

const fitflowPool = new pg.Pool({
  connectionString: process.env.FITFLOW_DATABASE_URL
});

async function main() {
  try {
    console.log('--- list organizations ---');
    const res = await fitflowPool.query("SELECT id, name, slug FROM organizations");
    console.log(res.rows);
  } catch (err) {
    console.error(err);
  } finally {
    await fitflowPool.end();
  }
}

main();
