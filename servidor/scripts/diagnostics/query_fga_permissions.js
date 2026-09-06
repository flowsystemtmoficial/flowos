import { pool } from '../../src/db.js';

async function main() {
  try {
    console.log('=== CONSULTANDO TABELA fga_user_permissions ===');
    const res = await pool.query('SELECT * FROM fga_user_permissions;');
    console.log(JSON.stringify(res.rows, null, 2));
  } catch (err) {
    console.error('Erro na consulta:', err);
  } finally {
    await pool.end();
  }
}

main();
