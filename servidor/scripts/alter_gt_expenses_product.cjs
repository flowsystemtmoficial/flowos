const { Pool } = require('pg');
require('dotenv').config();

const pool = new Pool({
  connectionString: process.env.GUARDIAN_DATABASE_URL
});

async function main() {
  const client = await pool.connect();
  try {
    console.log('Iniciando migração: Adicionando product_id em gt_expenses...');
    
    await client.query(`
      ALTER TABLE gt_expenses ADD COLUMN IF NOT EXISTS product_id VARCHAR(50);
    `);
    
    console.log('Migração concluída com sucesso.');
  } catch (err) {
    console.error('Erro na migração:', err);
  } finally {
    client.release();
    pool.end();
  }
}

main();
