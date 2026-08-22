import dotenv from 'dotenv';
dotenv.config({ path: '../.env' });

import { pool } from '../src/db.js';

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
