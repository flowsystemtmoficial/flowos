import pg from 'pg';
import dotenv from 'dotenv';
dotenv.config();

const { Client } = pg;
const client = new Client({
  connectionString: process.env.GUARDIAN_DATABASE_URL,
});

async function main() {
  await client.connect();
  const oldClientId = 'dafe766c-267c-4f68-ae63-2bed163c09d0';

  console.log(`--- REMOVENDO CLIENTE DUPLICADO ÓRFÃO (${oldClientId}) ---`);

  const deleteRes = await client.query('DELETE FROM gt_clients WHERE id = $1 RETURNING *', [oldClientId]);
  console.log('Cliente removido:', deleteRes.rows);

  await client.end();
}

main().catch(err => {
  console.error(err);
  process.exit(1);
});
