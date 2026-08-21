const { Pool } = require('pg');
const pool = new Pool({
  connectionString: 'postgresql://flowos_user:6KeDartHdffLnX1SFoh0KgkabAgH@localhost:5432/db_guardian?schema=public'
});

async function run() {
  try {
    const res = await pool.query('SELECT * FROM fga_user_permissions');
    console.log(JSON.stringify(res.rows, null, 2));
  } catch (err) {
    console.error('Erro:', err);
  } finally {
    await pool.end();
  }
}
run();
