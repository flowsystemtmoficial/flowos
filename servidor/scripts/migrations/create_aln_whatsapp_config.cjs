const { Pool } = require('pg');
const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '../../.env') });

const connectionString = process.env.ALINHAMENTO_DATABASE_URL || process.env.GUARDIAN_DATABASE_URL;
const pool = new Pool({ connectionString });

async function main() {
  const client = await pool.connect();
  try {
    console.log('Criando tabela aln_business_whatsapp_config...');
    await client.query('BEGIN');

    await client.query(`
      CREATE TABLE IF NOT EXISTS aln_business_whatsapp_config (
        owner_email TEXT PRIMARY KEY,
        display_name VARCHAR(150),
        category VARCHAR(100),
        description VARCHAR(256),
        profile_photo_url TEXT,
        catalog JSONB NOT NULL DEFAULT '[]',
        labels JSONB NOT NULL DEFAULT '[]',
        updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
      );
    `);

    await client.query('COMMIT');
    console.log('Tabela aln_business_whatsapp_config criada com sucesso.');
  } catch (e) {
    await client.query('ROLLBACK');
    console.error('Erro na migração:', e);
    process.exitCode = 1;
  } finally {
    client.release();
    await pool.end();
  }
}

main();
