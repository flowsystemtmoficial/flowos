import { fitflowPool } from '../../src/db_fitflow.js';
import { pool } from '../../src/db.js';

async function diagnose() {
  try {
    console.log('--- DIAGNÓSTICO BANCO FITFLOW ---');
    
    // 1. Listar organizações do FitFlow
    const orgsRes = await fitflowPool.query('SELECT id, name, subdomain, platform_plan FROM organizations');
    console.log('\nOrganizações (FitFlow):');
    console.table(orgsRes.rows);

    // 2. Listar usuários do FitFlow
    const usersRes = await fitflowPool.query('SELECT id, name, email, role, organization_id FROM users');
    console.log('\nUsuários (FitFlow):');
    console.table(usersRes.rows);

    // 3. Listar usuários globais e acessos se o pool global funcionar
    console.log('\n--- DIAGNÓSTICO BANCO GLOBAL (GUARDIAN) ---');
    try {
      const authUsersRes = await pool.query('SELECT id, email FROM auth_users');
      console.log('\nUsuários Globais:');
      console.table(authUsersRes.rows);

      const accessRes = await pool.query("SELECT user_id, app, role, organization_slug FROM user_app_access WHERE app = 'fitflow'");
      console.log('\nAcessos ao FitFlow:');
      console.table(accessRes.rows);
    } catch (e) {
      console.log('Não foi possível ler o banco global:', e.message);
    }

  } catch (err) {
    console.error('Erro no diagnóstico:', err);
  } finally {
    await fitflowPool.end();
    await pool.end();
  }
}

diagnose();
