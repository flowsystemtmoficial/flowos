import pg from 'pg';
const { Pool } = pg;
const pool = new Pool({
  connectionString: "postgresql://flowos_user:6KeDartHdffLnX1SFoh0KgkabAgH@localhost:5432/db_fitflow"
});

async function main() {
  try {
    const res = await pool.query(`
      SELECT column_name, data_type 
      FROM information_schema.columns 
      WHERE table_name = 'organizations'
    `);
    console.log("COLUNAS DA TABELA organizations:");
    console.log(JSON.stringify(res.rows, null, 2));
  } catch (err) {
    console.error(err);
  } finally {
    await pool.end();
  }
}

main();
