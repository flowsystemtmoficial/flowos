const { Client } = require('pg');
require('dotenv').config();

const dbUrl = process.env.BARBERFLOW_DATABASE_URL;

if (!dbUrl) {
  console.error('BARBERFLOW_DATABASE_URL not found in .env');
  process.exit(1);
}

const client = new Client({ connectionString: dbUrl });

async function run() {
  try {
    await client.connect();
    console.log('Connected to db_barberflow. Running whitelabel migrations...');

    await client.query('ALTER TABLE organizations ADD COLUMN IF NOT EXISTS subdomain VARCHAR(100)');
    await client.query('ALTER TABLE organizations ADD COLUMN IF NOT EXISTS app_name VARCHAR(100)');
    await client.query('ALTER TABLE organizations ADD COLUMN IF NOT EXISTS package_id VARCHAR(100)');
    await client.query("ALTER TABLE organizations ADD COLUMN IF NOT EXISTS primary_color VARCHAR(7) DEFAULT '#00F0FF'");
    await client.query("ALTER TABLE organizations ADD COLUMN IF NOT EXISTS secondary_color VARCHAR(7) DEFAULT '#0B0C10'");
    await client.query('ALTER TABLE organizations ADD COLUMN IF NOT EXISTS logo_url VARCHAR(512)');
    await client.query('ALTER TABLE organizations ADD COLUMN IF NOT EXISTS login_video_url VARCHAR(512)');
    await client.query("ALTER TABLE organizations ADD COLUMN IF NOT EXISTS version_name VARCHAR(20) DEFAULT '1.0.0'");
    await client.query('ALTER TABLE organizations ADD COLUMN IF NOT EXISTS version_code INTEGER DEFAULT 1');

    console.log('BarberFlow whitelabel migration completed successfully!');
  } catch (err) {
    console.error('Error running migration:', err);
    process.exit(1);
  } finally {
    await client.end();
  }
}

run();
