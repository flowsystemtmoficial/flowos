const { Client } = require('pg');
require('dotenv').config();

const dbUrl = process.env.GUARDIAN_DATABASE_URL;

if (!dbUrl) {
  console.error("GUARDIAN_DATABASE_URL not found in .env");
  process.exit(1);
}

const client = new Client({ connectionString: dbUrl });

async function run() {
  try {
    await client.connect();
    console.log("Connected to the database. Running migrations for ecosystem_configs table...");

    await client.query("ALTER TABLE ecosystem_configs ADD COLUMN IF NOT EXISTS monthly_price NUMERIC DEFAULT 0.0");
    await client.query("ALTER TABLE ecosystem_configs ADD COLUMN IF NOT EXISTS setup_fee NUMERIC DEFAULT 0.0");
    await client.query("ALTER TABLE ecosystem_configs ADD COLUMN IF NOT EXISTS margin_percent NUMERIC DEFAULT 0.0");

    console.log("Migration completed successfully!");
  } catch (err) {
    console.error("Error running migration:", err);
    process.exit(1);
  } finally {
    await client.end();
  }
}

run();
