import { pool } from '../../src/db.js';

(async () => {
  try {
    console.log('Atualizando a data de expiração do Douglas para o passado...');
    const res = await pool.query(
      `UPDATE auth_users 
       SET agenda_os_paid_until = NOW() - INTERVAL '1 day' 
       WHERE email = 'douglas@flowos.com' 
       RETURNING email, agenda_os_plan, agenda_os_paid_until`
    );
    console.log('Resultado:', res.rows);
    process.exit(0);
  } catch (err) {
    console.error('Erro ao atualizar o banco de dados:', err);
    process.exit(1);
  }
})();
