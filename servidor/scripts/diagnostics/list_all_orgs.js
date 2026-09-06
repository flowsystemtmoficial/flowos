import pg from 'pg';
import dotenv from 'dotenv';

dotenv.config();

const fitflowPool = new pg.Pool({
  connectionString: process.env.FITFLOW_DATABASE_URL
});

async function main() {
  try {
    console.log('--- all organizations ---');
    const orgRes = await fitflowPool.query("SELECT id, name, slug FROM organizations");
    console.log(orgRes.rows);
    
    console.log('--- all members ---');
    const memberRes = await fitflowPool.query("SELECT id, name, email, organization_id FROM members");
    console.log(memberRes.rows);
  } catch (err) {
    console.error(err);
  } finally {
    await fitflowPool.end();
  }
}

main();
