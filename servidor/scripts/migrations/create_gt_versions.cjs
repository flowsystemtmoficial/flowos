const { Pool } = require('pg');
const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '../../.env') });

let connectionString = process.env.GUARDIAN_DATABASE_URL;
if (connectionString && connectionString.startsWith('"') && connectionString.endsWith('"')) {
  connectionString = connectionString.slice(1, -1);
}

console.log('Iniciando migração...');
console.log('Caminho do env:', path.join(__dirname, '../../.env'));
console.log('Connection String configurada:', connectionString ? 'Sim (carregada)' : 'Não (nula/vazia)');

const pool = new Pool({
  connectionString: connectionString
});

async function main() {
  try {
    console.log('Criando tabela gt_versions...');
    await pool.query(`
      CREATE TABLE IF NOT EXISTS gt_versions (
        id UUID PRIMARY KEY,
        product_id VARCHAR(50) NOT NULL,
        version_name VARCHAR(50) NOT NULL,
        release_title VARCHAR(255) NOT NULL,
        release_notes TEXT,
        status VARCHAR(50) DEFAULT 'planning',
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
    `);
    console.log('Tabela gt_versions criada ou já existente!');

    console.log('Adicionando coluna version_id na tabela gt_tasks...');
    await pool.query(`
      ALTER TABLE gt_tasks
      ADD COLUMN IF NOT EXISTS version_id UUID REFERENCES gt_versions(id) ON DELETE SET NULL;
    `);
    console.log('Coluna version_id adicionada à gt_tasks com sucesso!');
  } catch (e) {
    console.error('Erro na migração:', e);
  } finally {
    await pool.end();
  }
}

main();
