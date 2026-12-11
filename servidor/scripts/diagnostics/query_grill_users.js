import { grillPool } from '../../src/db_grill.js';

async function run() {
  try {
    const resUsers = await grillPool.query('SELECT * FROM grill_users');
    console.log('--- GRILL_USERS ---');
    console.log(resUsers.rows);
    
    const resOrgs = await grillPool.query('SELECT * FROM organizations');
    console.log('--- ORGANIZATIONS ---');
    console.log(resOrgs.rows);

    const resTables = await grillPool.query('SELECT * FROM grill_tables');
    console.log('--- GRILL_TABLES ---');
    console.log(resTables.rows);
  } catch (err) {
    console.error('Error running query:', err);
  } finally {
    await grillPool.end();
  }
}

run();
