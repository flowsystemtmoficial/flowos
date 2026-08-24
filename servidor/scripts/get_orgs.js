import pg from 'pg';
import dotenv from 'dotenv';
import path from 'path';
import { fileURLToPath } from 'url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

// Carrega o .env localizado na raiz do servidor
dotenv.config({ path: path.join(__dirname, '../.env') });

const { Pool } = pg;

if (!process.env.FITFLOW_DATABASE_URL) {
  console.error('Erro: FITFLOW_DATABASE_URL não configurada no .env');
  process.exit(1);
}

const pool = new Pool({
  connectionString: process.env.FITFLOW_DATABASE_URL,
});

async function main() {
  try {
    const { rows } = await pool.query(
      "SELECT slug, name FROM organizations WHERE status = 'active' ORDER BY name ASC"
    );
    if (rows.length === 0) {
      console.error('Nenhuma organização ativa encontrada no banco.');
      process.exit(1);
    }
    rows.forEach(row => {
      console.log(`${row.slug}|${row.name}`);
    });
  } catch (err) {
    console.error('Erro ao buscar organizações:', err.message);
    process.exit(1);
  } finally {
    await pool.end();
  }
}

main();
