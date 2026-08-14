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
    console.log("Connected to Guardian DB.");
    
    // Create column 'quantity' with default 1
    const query = `
      ALTER TABLE gt_expenses 
      ADD COLUMN IF NOT EXISTS quantity INTEGER DEFAULT 1;
    `;
    
    await client.query(query);
    console.log("Successfully added column 'quantity' to 'gt_expenses'.");
  } catch (error) {
    console.error("Error executing migration:", error);
  } finally {
    await client.end();
    console.log("Database connection closed.");
  }
}

run();
