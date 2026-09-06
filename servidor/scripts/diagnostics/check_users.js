import pg from 'pg';
import dotenv from 'dotenv';
dotenv.config();

const { Pool } = pg;
const pool = new Pool({
  connectionString: process.env.GUARDIAN_DATABASE_URL,
});

async function main() {
  try {
    console.log('Conectando ao banco...');
    const res = await pool.query('SELECT id, username, email, role, app, organization_slug, active FROM auth_users');
    console.log('Usuários cadastrados na tabela auth_users:');
    console.table(res.rows);
  } catch (err) {
    console.error('Erro ao consultar banco:', err.message);
  } finally {
    await pool.end();
  }
}

main();
