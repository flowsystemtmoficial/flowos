import pg from 'pg';
import dotenv from 'dotenv';
dotenv.config();

const { Client } = pg;
const client = new Client({
  connectionString: process.env.GUARDIAN_DATABASE_URL,
});

async function main() {
  await client.connect();

  console.log('--- BUSCANDO GABRIEL NO BANCO ---');
  const gtClients = await client.query("SELECT * FROM gt_clients WHERE email LIKE '%gabriel%'");
  console.log('gt_clients (raw):');
  console.log(gtClients.rows);

  await client.end();
}

main().catch(err => {
  console.error(err);
  process.exit(1);
});
