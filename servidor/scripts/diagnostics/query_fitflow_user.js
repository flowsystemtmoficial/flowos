import { fitflowPool } from '../../src/db_fitflow.js';

async function main() {
  try {
    console.log('=== DIAGNÓSTICO FITFLOW: USUÁRIO john@gmail.com ===');
    const userRes = await fitflowPool.query(
      'SELECT id, name, email, role, organization_id FROM users WHERE email = $1 LIMIT 1',
      ['john@gmail.com']
    );
    console.log('Usuário na tabela "users":', JSON.stringify(userRes.rows[0], null, 2));

    const memberRes = await fitflowPool.query(
      'SELECT id, name, email, plan_id, category_id FROM members WHERE email = $1 LIMIT 1',
      ['john@gmail.com']
    );
    console.log('Membro na tabela "members":', JSON.stringify(memberRes.rows[0], null, 2));

    console.log('\n=== LISTANDO ORGANIZAÇÕES CADASTRADAS NO FITFLOW ===');
    const orgsRes = await fitflowPool.query('SELECT id, name FROM organizations;');
    console.log(JSON.stringify(orgsRes.rows, null, 2));

    console.log('\n=== ÚLTIMOS 5 USUÁRIOS CADASTRADOS NO FITFLOW ===');
    const lastUsers = await fitflowPool.query('SELECT id, name, email, role, organization_id FROM users ORDER BY id DESC LIMIT 5;');
    console.log(JSON.stringify(lastUsers.rows, null, 2));

  } catch (err) {
    console.error('Erro na consulta de diagnóstico:', err);
  } finally {
    await fitflowPool.end();
  }
}

main();
