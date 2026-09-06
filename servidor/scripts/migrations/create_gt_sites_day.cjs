const { Pool } = require('pg');
const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '../../.env') });

const pool = new Pool({
  connectionString: process.env.GUARDIAN_DATABASE_URL
});

async function main() {
  const client = await pool.connect();
  try {
    console.log('Criando tabela gt_sites_day ...');
    await client.query('BEGIN');

    await client.query(`
      CREATE TABLE IF NOT EXISTS gt_sites_day (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        day_key DATE NOT NULL,
        user_email VARCHAR(255) NOT NULL,
        day_started BOOLEAN NOT NULL DEFAULT FALSE,
        done_steps JSONB NOT NULL DEFAULT '[]'::jsonb,
        contacted_keys JSONB NOT NULL DEFAULT '[]'::jsonb,
        day_leads JSONB NOT NULL DEFAULT '[]'::jsonb,
        niche VARCHAR(200) NOT NULL DEFAULT 'barbearias',
        city VARCHAR(200) NOT NULL DEFAULT 'Itapipoca',
        search_results JSONB NOT NULL DEFAULT '[]'::jsonb,
        selected_indexes JSONB NOT NULL DEFAULT '[]'::jsonb,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        UNIQUE (day_key, user_email)
      );
    `);

    await client.query(`
      CREATE INDEX IF NOT EXISTS idx_gt_sites_day_user_day
      ON gt_sites_day(user_email, day_key DESC);
    `);

    await client.query('COMMIT');
    console.log('Tabela gt_sites_day criada com sucesso.');
  } catch (e) {
    await client.query('ROLLBACK');
    console.error('Erro ao criar gt_sites_day:', e);
    process.exitCode = 1;
  } finally {
    client.release();
    await pool.end();
  }
}

main();
