import { fitflowPool } from '../../src/db_fitflow.js';

async function run() {
  try {
    console.log('=== BUSCANDO FATURAS NO BANCO DE DADOS FITFLOW ===');
    const invoices = await fitflowPool.query('SELECT * FROM fit_invoices ORDER BY created_at DESC');
    console.log(`Total de faturas encontradas: ${invoices.rows.length}`);
    for (const inv of invoices.rows) {
      console.log(`ID: ${inv.id} | Plan: ${inv.plan_name} | Status: ${inv.status} | Org ID: ${inv.organization_id} | Created: ${inv.created_at}`);
    }

    if (invoices.rows.length === 0) {
      console.log('Nenhuma fatura encontrada para testar.');
      process.exit(0);
    }

    const testInvoice = invoices.rows.find(i => i.status === 'pending') || invoices.rows[0];
    console.log(`\n=== TESTANDO MARK AS PAID PARA A FATURA ID: ${testInvoice.id} ===`);

    const subscriptionPaymentId = testInvoice.id;
    
    // Simula a lógica de 'platformSubscription:markAsPaid'
    console.log(`[Passo 1] Buscando fatura...`);
    const invoiceRes = await fitflowPool.query(
      'SELECT * FROM fit_invoices WHERE id = $1 LIMIT 1',
      [subscriptionPaymentId]
    );
    console.log(`Linhas retornadas: ${invoiceRes.rows.length}`);
    if (invoiceRes.rows.length === 0) throw new Error('Fatura não encontrada');
    const invoice = invoiceRes.rows[0];

    console.log(`[Passo 2] Atualizando status para paid...`);
    await fitflowPool.query(
      "UPDATE fit_invoices SET status = 'paid', paid_at = NOW(), updated_at = NOW() WHERE id = $1",
      [subscriptionPaymentId]
    );

    console.log(`[Passo 3] Atualizando organizacao...`);
    if (invoice.plan_name === 'site-addon') {
      await fitflowPool.query(
        "UPDATE organizations SET site_enabled = TRUE WHERE id = $1",
        [invoice.organization_id]
      );
    } else if (invoice.plan_name === 'events-addon') {
      await fitflowPool.query(
        "UPDATE organizations SET events_enabled = TRUE WHERE id = $1",
        [invoice.organization_id]
      );
    } else {
      await fitflowPool.query(
        "UPDATE organizations SET platform_plan = $1 WHERE id = $2",
        [invoice.plan_name, invoice.organization_id]
      );
    }

    console.log('✓ Sucesso ao marcar como pago!');
  } catch (e) {
    console.error('❌ ERRO NO TESTE:', e);
  } finally {
    await fitflowPool.end();
  }
}

run();
