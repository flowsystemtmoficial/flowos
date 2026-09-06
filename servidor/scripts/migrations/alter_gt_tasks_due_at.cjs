const { Pool } = require('pg');
const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '../../.env') });

const pool = new Pool({
  connectionString: process.env.GUARDIAN_DATABASE_URL
});

async function main() {
  try {
    console.log('Adicionando coluna due_at na tabela gt_tasks...');
    await pool.query(`
      ALTER TABLE gt_tasks
      ADD COLUMN IF NOT EXISTS due_at TIMESTAMPTZ;
    `);
    console.log('Coluna due_at adicionada com sucesso!');
  } catch (e) {
    console.error('Erro ao adicionar coluna due_at:', e);
    process.exitCode = 1;
  } finally {
    await pool.end();
  }
}

main();
