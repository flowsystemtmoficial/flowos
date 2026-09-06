import { fitflowPool } from '../../src/db_fitflow.js';

async function run() {
  try {
    const res = await fitflowPool.query(`
      SELECT column_name, data_type 
      FROM information_schema.columns 
      WHERE table_name = 'members';
    `);
    console.log("COLUNAS DA TABELA members:");
    console.log(JSON.stringify(res.rows, null, 2));
  } catch (err) {
    console.error("Erro ao consultar schema:", err);
  } finally {
    await fitflowPool.end();
  }
}

run();
