import dotenv from 'dotenv';
import path from 'path';
import { fileURLToPath } from 'url';
import { pool } from '../../src/db.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
dotenv.config({ path: path.join(__dirname, '../../.env') });

async function test() {
  try {
    const email = 'gabrielsantosoficial77@gmail.com';
    const authRes = await pool.query('SELECT * FROM auth_users WHERE LOWER(email) = LOWER($1) LIMIT 1', [email]);
    console.log('Auth user in auth_users:');
    console.log(authRes.rows);

    const clientRes = await pool.query('SELECT * FROM gt_clients WHERE LOWER(email) = LOWER($1) LIMIT 1', [email]);
    console.log('Client in gt_clients:');
    console.log(clientRes.rows);
  } catch (err) {
    console.error('Erro:', err);
  } finally {
    await pool.end();
  }
}

test();
