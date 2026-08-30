/**
 * Migration: Sentinela GPS improvements
 * - speed_limit_kmh + history_retention_days on gt_vehicles
 * - history_retention_days on gt_clients
 * - gt_geofences table (PostGIS)
 * - gt_geofence_state for enter/exit tracking
 */
const pg = require('pg');
const dotenv = require('dotenv');

dotenv.config();

const pool = new pg.Pool({
  connectionString: process.env.GUARDIAN_DATABASE_URL,
});

async function run() {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');

    await client.query(`
      ALTER TABLE gt_vehicles
        ADD COLUMN IF NOT EXISTS speed_limit_kmh INTEGER DEFAULT 120,
        ADD COLUMN IF NOT EXISTS history_retention_days INTEGER DEFAULT 7
    `);

    await client.query(`
      ALTER TABLE gt_clients
        ADD COLUMN IF NOT EXISTS history_retention_days INTEGER DEFAULT 7
    `);

    await client.query(`
      CREATE TABLE IF NOT EXISTS gt_geofences (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        vehicle_id UUID NOT NULL REFERENCES gt_vehicles(id) ON DELETE CASCADE,
        name VARCHAR(100) NOT NULL,
        geometry GEOMETRY(POLYGON, 4326) NOT NULL,
        active BOOLEAN DEFAULT true,
        notify_enter BOOLEAN DEFAULT true,
        notify_exit BOOLEAN DEFAULT true,
        last_state VARCHAR(20) DEFAULT 'unknown',
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      )
    `);

    await client.query(`
      CREATE INDEX IF NOT EXISTS idx_gt_geofences_vehicle_id ON gt_geofences(vehicle_id)
    `);

    await client.query(`
      CREATE INDEX IF NOT EXISTS idx_gt_geofences_geometry ON gt_geofences USING GIST(geometry)
    `);

    await client.query('COMMIT');
    console.log('[Migration] Sentinela GPS improvements applied successfully.');
  } catch (err) {
    await client.query('ROLLBACK');
    console.error('[Migration] Failed:', err.message);
    process.exit(1);
  } finally {
    client.release();
    await pool.end();
  }
}

run();
