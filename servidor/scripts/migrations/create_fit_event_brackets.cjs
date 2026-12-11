const { Pool } = require('pg');
const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '../../.env') });

const pool = new Pool({
  connectionString: process.env.FITFLOW_DATABASE_URL || process.env.GUARDIAN_DATABASE_URL,
});

async function main() {
  try {
    console.log('Criando tabela fit_event_brackets...');
    await pool.query('CREATE EXTENSION IF NOT EXISTS "uuid-ossp"');
    await pool.query(`
      CREATE TABLE IF NOT EXISTS fit_event_brackets (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        event_id UUID NOT NULL REFERENCES fit_events(id) ON DELETE CASCADE,
        division_key VARCHAR(200) NOT NULL,
        division_label VARCHAR(200) NOT NULL,
        bracket_json JSONB NOT NULL,
        generated_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW(),
        UNIQUE (event_id, division_key)
      );
    `);
    await pool.query(`
      CREATE INDEX IF NOT EXISTS idx_fit_event_brackets_event_id
      ON fit_event_brackets (event_id);
    `);
    console.log('Tabela fit_event_brackets criada com sucesso.');
  } catch (e) {
    console.error('Erro ao criar tabela fit_event_brackets:', e);
    process.exitCode = 1;
  } finally {
    await pool.end();
  }
}

main();
