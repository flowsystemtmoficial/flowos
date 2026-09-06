import { pool } from '../../src/db.js';
import { barberPool } from '../../src/db_barber.js';

async function main() {
  const targetEmail = 'gabriel@gmail.com';
  try {
    console.log(`=== DADOS PARA ${targetEmail} EM auth_users (Global) ===`);
    const authUsers = await pool.query(
      "SELECT id, username, email, role, app, photo_url FROM auth_users WHERE email = $1;",
      [targetEmail]
    );
    console.log(authUsers.rows);

    console.log(`\n=== DADOS PARA ${targetEmail} EM members (Barber Local) ===`);
    const members = await barberPool.query(
      "SELECT id, name, email, phone, username, role, photo_url FROM members WHERE email = $1;",
      [targetEmail]
    );
    console.log(members.rows);

    console.log(`\n=== DADOS PARA ${targetEmail} EM users (Barber Local) ===`);
    const users = await barberPool.query(
      "SELECT id, name, email, role, organization_id FROM users WHERE email = $1;",
      [targetEmail]
    );
    console.log(users.rows);

  } catch (e) {
    console.error("Erro na consulta:", e);
  } finally {
    await pool.end();
    await barberPool.end();
  }
}

main();
