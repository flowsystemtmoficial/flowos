const { Pool } = require('pg');
const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '../.env') });

const pool = new Pool({
  connectionString: process.env.GUARDIAN_DATABASE_URL
});

async function main() {
  try {
    console.log('Adicionando coluna product_id na tabela gt_tasks...');
    await pool.query(`
      ALTER TABLE gt_tasks
      ADD COLUMN IF NOT EXISTS product_id VARCHAR(50);
    `);
    console.log('Coluna adicionada com sucesso!');
  } catch (e) {
    console.error('Erro ao adicionar coluna:', e);
  } finally {
    await pool.end();
  }
}

main();
