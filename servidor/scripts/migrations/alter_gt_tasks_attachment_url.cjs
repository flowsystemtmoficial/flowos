const { Pool } = require('pg');
const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '../../.env') });

const pool = new Pool({
  connectionString: process.env.GUARDIAN_DATABASE_URL
});

async function main() {
  try {
    console.log('Adicionando coluna attachment_url na tabela gt_tasks...');
    await pool.query(`
      ALTER TABLE gt_tasks
      ADD COLUMN IF NOT EXISTS attachment_url TEXT;
    `);
    console.log('Coluna attachment_url adicionada com sucesso!');
  } catch (e) {
    console.error('Erro ao adicionar coluna attachment_url:', e);
    process.exitCode = 1;
  } finally {
    await pool.end();
  }
}

main();
