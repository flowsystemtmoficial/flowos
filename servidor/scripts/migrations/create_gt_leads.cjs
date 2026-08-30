const { Pool } = require('pg');
const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '../../.env') });

let connectionString = process.env.GUARDIAN_DATABASE_URL;
if (connectionString && connectionString.startsWith('"') && connectionString.endsWith('"')) {
  connectionString = connectionString.slice(1, -1);
}

const pool = new Pool({ connectionString });

async function main() {
  try {
    await pool.query(`CREATE EXTENSION IF NOT EXISTS "uuid-ossp";`);

    await pool.query(`
      CREATE TABLE IF NOT EXISTS gt_leads (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        name VARCHAR(255) NOT NULL,
        phone VARCHAR(50),
        whatsapp VARCHAR(50),
        email VARCHAR(255),
        address TEXT,
        city VARCHAR(100),
        website VARCHAR(500),
        google_place_id VARCHAR(255),
        google_rating NUMERIC(3,1),
        google_maps_url TEXT,
        latitude DOUBLE PRECISION,
        longitude DOUBLE PRECISION,
        niche VARCHAR(255),
        product_id VARCHAR(50) NOT NULL DEFAULT 'barberflow',
        status VARCHAR(50) NOT NULL DEFAULT 'novo',
        source VARCHAR(50) NOT NULL DEFAULT 'manual',
        notes TEXT,
        owner_name VARCHAR(255),
        next_action_date TIMESTAMPTZ,
        created_by VARCHAR(255),
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
    `);

    await pool.query(`
      CREATE UNIQUE INDEX IF NOT EXISTS gt_leads_google_place_id_idx
      ON gt_leads (google_place_id)
      WHERE google_place_id IS NOT NULL;
    `);

    await pool.query(`
      CREATE INDEX IF NOT EXISTS gt_leads_status_idx ON gt_leads (status);
    `);

    await pool.query(`
      CREATE INDEX IF NOT EXISTS gt_leads_product_id_idx ON gt_leads (product_id);
    `);

    await pool.query(`
      CREATE INDEX IF NOT EXISTS gt_leads_city_idx ON gt_leads (city);
    `);

    console.log('Tabela gt_leads criada ou já existente!');
  } catch (e) {
    console.error('Erro na migração:', e);
    process.exit(1);
  } finally {
    await pool.end();
  }
}

main();
