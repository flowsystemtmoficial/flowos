import { fitflowPool } from '../../src/db_fitflow.js';
import { fitflowActions } from '../../src/routes/fitflow_routes.js';
import jwt from 'jsonwebtoken';
import dotenv from 'dotenv';

dotenv.config();

const JWT_SECRET = process.env.JWT_SECRET || 'CHANGE_ME_IN_PRODUCTION';

async function testEventsAddon() {
  console.log('=== INICIANDO TESTE DO MÓDULO DE EVENTOS DE PONTA A PONTA ===');
  
  try {
    // 1. Buscar usuário administrador
    const userRes = await fitflowPool.query(
      'SELECT id, name, email, organization_id FROM users WHERE email = $1 LIMIT 1',
      ['admin@example.com']
    );

    if (userRes.rows.length === 0) {
      console.error('ERRO: Usuário admin@example.com não encontrado.');
      return;
    }

    const adminUser = userRes.rows[0];
    const organizationId = adminUser.organization_id;
    console.log(`[Teste] Usuário admin: ${adminUser.name} (${adminUser.email}), CT: ${organizationId}`);

    // Gerar token real
    const token = jwt.sign({ email: adminUser.email }, JWT_SECRET);

    // Mock do request object esperado
    const req = {
      body: { token },
      headers: {
        authorization: `Bearer ${token}`
      }
    };

    // Garantir estado inicial: desativado
    console.log('\n[Passo 1] Resetando estado inicial do events_enabled para FALSE...');
    await fitflowPool.query(
      'UPDATE organizations SET events_enabled = FALSE WHERE id = $1',
      [organizationId]
    );

    // 2. Verificar status inicial (deve ser false)
    console.log('\n[Passo 2] Buscando status inicial do add-on...');
    const initStatusRes = await fitflowActions['platformAddon:getEventsStatus'](req, { token });
    console.log('Status retornado:', initStatusRes);
    if (initStatusRes.eventsEnabled !== false) {
      throw new Error('Falha: O status inicial deveria ser FALSE');
    }
    console.log('✓ Status inicial está correto (FALSE)');

    // 3. Chamar ativação (gera PIX)
    console.log('\n[Passo 3] Solicitando ativação do add-on (gerando PIX)...');
    const actRes = await fitflowActions['platformAddon:activateEvents'](req, { token });
    console.log('Retorno da ativação:', actRes);
    if (!actRes.success || !actRes.subscriptionPaymentId) {
      throw new Error('Falha: A ativação não retornou success ou subscriptionPaymentId');
    }
    console.log(`✓ PIX Gerado com sucesso! ID de pagamento interno: ${actRes.subscriptionPaymentId}`);

    // 4. Verificar se a fatura foi gravada no banco
    console.log('\n[Passo 4] Consultando fatura no banco de dados...');
    const invoiceRes = await fitflowPool.query(
      'SELECT * FROM fit_invoices WHERE id = $1',
      [actRes.subscriptionPaymentId]
    );
    if (invoiceRes.rows.length === 0) {
      throw new Error('Falha: Fatura correspondente não encontrada no banco');
    }
    const invoice = invoiceRes.rows[0];
    console.log(`Fatura encontrada: Plan: ${invoice.plan_name}, Amount: ${invoice.amount_cents} cents, Status: ${invoice.status}`);
    if (invoice.plan_name !== 'events-addon' || invoice.status !== 'pending') {
      throw new Error('Falha: Os metadados da fatura estão incorretos');
    }
    console.log('✓ Fatura no banco validada com sucesso');

    // 5. Simular webhook / aprovação de pagamento
    console.log('\n[Passo 5] Simulando aprovação de pagamento via platformSubscription:markAsPaid...');
    const payRes = await fitflowActions['platformSubscription:markAsPaid'](req, {
      subscriptionPaymentId: actRes.subscriptionPaymentId
    });
    console.log('Retorno do pagamento:', payRes);
    if (!payRes.success) {
      throw new Error('Falha: O pagamento não retornou sucesso');
    }

    // 6. Verificar se events_enabled foi para TRUE
    console.log('\n[Passo 6] Buscando novo status de eventos...');
    const finalStatusRes = await fitflowActions['platformAddon:getEventsStatus'](req, { token });
    console.log('Status retornado:', finalStatusRes);
    if (finalStatusRes.eventsEnabled !== true) {
      throw new Error('Falha: events_enabled deveria ser TRUE após o pagamento');
    }
    console.log('✓ Status de eventos ativo validado com sucesso (TRUE)');

    // 7. Testar desativação do add-on
    console.log('\n[Passo 7] Testando cancelamento/desativação do add-on...');
    const deactivateRes = await fitflowActions['platformAddon:deactivateEvents'](req, { token });
    console.log('Retorno da desativação:', deactivateRes);
    
    // Verificar se voltou para FALSE
    const postDeactivateRes = await fitflowActions['platformAddon:getEventsStatus'](req, { token });
    console.log('Status retornado após cancelamento:', postDeactivateRes);
    if (postDeactivateRes.eventsEnabled !== false) {
      throw new Error('Falha: events_enabled deveria ser FALSE após o cancelamento');
    }
    console.log('✓ Desativação e cancelamento validados com sucesso (FALSE)');

    console.log('\n=== TODO O FLUXO DE EVENTOS ADDO-ON FOI VALIDADO COM SUCESSO! ===');

  } catch (err) {
    console.error('\n❌ ERRO NO TESTE DE INTEGRAÇÃO:', err.message);
  } finally {
    await fitflowPool.end();
  }
}

testEventsAddon();
