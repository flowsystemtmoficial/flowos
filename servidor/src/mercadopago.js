import crypto from 'crypto';
import { pool } from './db.js';
import { fitflowPool } from './db_fitflow.js';
import { ensureNextMonthlyPayment, syncMemberPaymentStatus } from './fitflow_billing_helpers.js';
// Importa helper de geração automática de faturas
import { generateNextMonthlyInvoice } from './billing_helpers.js';

// Retorna a lista de contas do Mercado Pago configuradas no ambiente
const getMPAccounts = () => {
  const accounts = [];
  if (process.env.MP_TOKEN_1) accounts.push({ index: 1, token: process.env.MP_TOKEN_1 });
  if (process.env.MP_TOKEN_2) accounts.push({ index: 2, token: process.env.MP_TOKEN_2 });
  if (process.env.MP_TOKEN_3) accounts.push({ index: 3, token: process.env.MP_TOKEN_3 });
  return accounts;
};

// Seleciona a próxima conta com base no round-robin persistido na tabela gt_invoices
const getNextMPAccount = async () => {
  const accounts = getMPAccounts();
  if (accounts.length === 0) {
    throw new Error('Nenhum token do Mercado Pago configurado no servidor (.env).');
  }

  try {
    // Busca a última fatura criada para descobrir qual conta foi usada por último
    const res = await pool.query(
      'SELECT mp_account_used FROM gt_invoices ORDER BY created_at DESC LIMIT 1'
    );
    if (res.rows.length > 0) {
      const lastUsedIndex = res.rows[0].mp_account_used;
      // Encontra a posição circular do próximo token
      const currentIndex = accounts.findIndex(acc => acc.index === lastUsedIndex);
      const nextIndex = (currentIndex + 1) % accounts.length;
      return accounts[nextIndex];
    }
  } catch (e) {
    console.error('[MercadoPago] Erro ao buscar última conta usada no round-robin:', e.message);
  }
  
  // Padrão: retorna a primeira conta se não houver histórico ou falhar
  return accounts[0];
};

/**
 * Cria um pagamento PIX no Mercado Pago rotacionando as contas configuradas
 */
export const createPixPayment = async (amount, description, clientEmail, clientName, invoiceId) => {
  const account = await getNextMPAccount();
  console.log(`[MercadoPago] Criando pagamento de R$ ${amount} usando Conta Index ${account.index}`);

  const idempotencyKey = crypto.randomUUID();
  const firstName = clientName.split(' ')[0] || 'Cliente';
  const lastName = clientName.split(' ').slice(1).join(' ') || 'Sentinela';

  const response = await fetch('https://api.mercadopago.com/v1/payments', {
    method: 'POST',
    headers: {
      'Authorization': `Bearer ${account.token}`,
      'Content-Type': 'application/json',
      'X-Idempotency-Key': idempotencyKey
    },
    body: JSON.stringify({
      transaction_amount: amount,
      description: description,
      payment_method_id: 'pix',
      external_reference: invoiceId,
      payer: {
        email: clientEmail,
        first_name: firstName,
        last_name: lastName
      }
    })
  });

  if (!response.ok) {
    const errBody = await response.text();
    throw new Error(`Erro na API do Mercado Pago: ${response.status} - ${errBody}`);
  }

  const data = await response.json();

  if (!data.point_of_interaction || !data.point_of_interaction.transaction_data) {
    throw new Error('Retorno do Mercado Pago não contém dados da transação PIX.');
  }

  return {
    paymentId: data.id.toString(),
    qrCode: data.point_of_interaction.transaction_data.qr_code,
    qrCodeBase64: data.point_of_interaction.transaction_data.qr_code_base64,
    mpAccountUsed: account.index
  };
};

/**
 * Consulta os detalhes de um pagamento no Mercado Pago
 */
export const getPaymentDetails = async (paymentId, accountIndex) => {
  if (paymentId && paymentId.toString().startsWith('fake_')) {
    return {
      payment: {
        status: 'approved',
        id: paymentId
      },
      accountUsed: accountIndex || 0
    };
  }

  const accounts = getMPAccounts();
  const account = accounts.find(acc => acc.index === accountIndex);

  if (!account) {
    console.warn(`[MercadoPago] Conta de índice ${accountIndex} não encontrada. Buscando pagamento ${paymentId} em todas as contas...`);
    for (const acc of accounts) {
      try {
        const payment = await checkPaymentWithToken(paymentId, acc.token);
        if (payment) {
          return { payment, accountUsed: acc.index };
        }
      } catch (e) {
        // Ignora erro e testa o próximo token
      }
    }
    throw new Error(`Pagamento ${paymentId} não pôde ser encontrado em nenhuma conta cadastrada.`);
  }

  const payment = await checkPaymentWithToken(paymentId, account.token);
  if (!payment) {
    throw new Error(`Pagamento ${paymentId} não encontrado na conta ${accountIndex}.`);
  }

  return { payment, accountUsed: account.index };
};

const checkPaymentWithToken = async (paymentId, token) => {
  const response = await fetch(`https://api.mercadopago.com/v1/payments/${paymentId}`, {
    method: 'GET',
    headers: {
      'Authorization': `Bearer ${token}`
    }
  });

  if (response.ok) {
    return await response.json();
  }
  return null;
};

/**
 * Trata o webhook do Mercado Pago para pagamentos aprovados e ativa/renova a assinatura
 */
export const handleMercadoPagoWebhook = async (paymentId) => {
  console.log(`[MercadoPago Webhook] Processando notificação para pagamento ID: ${paymentId}`);

  // 1. Localiza a fatura correspondente no banco de dados para saber qual conta foi usada
  let invoice = null;
  let isFitflow = false;
  let isFitflowMember = false;

  const invoiceRes = await pool.query(
    'SELECT * FROM gt_invoices WHERE payment_id = $1 LIMIT 1',
    [paymentId.toString()]
  );

  if (invoiceRes.rows.length > 0) {
    invoice = invoiceRes.rows[0];
  } else {
    // Busca no db_fitflow (invoices de assinatura)
    try {
      const fitflowInvoiceRes = await fitflowPool.query(
        'SELECT * FROM fit_invoices WHERE payment_id = $1 LIMIT 1',
        [paymentId.toString()]
      );
      if (fitflowInvoiceRes.rows.length > 0) {
        invoice = fitflowInvoiceRes.rows[0];
        isFitflow = true;
      } else {
        // Busca na tabela de pagamentos de alunos do FitFlow
        const fitflowMemberPaymentRes = await fitflowPool.query(
          'SELECT * FROM payments WHERE mercadopago_payment_id = $1 LIMIT 1',
          [paymentId.toString()]
        );
        if (fitflowMemberPaymentRes.rows.length > 0) {
          invoice = fitflowMemberPaymentRes.rows[0];
          isFitflowMember = true;
        }
      }
    } catch (e) {
      console.error('[MercadoPago Webhook] Erro ao buscar no db_fitflow:', e.message);
    }
  }

  if (!invoice) {
    console.warn(`[MercadoPago Webhook] Fatura para o pagamento ${paymentId} não encontrada em nenhum banco.`);
    return;
  }

  // Se já foi paga, ignora
  if (invoice.status === 'paid') {
    console.log(`[MercadoPago Webhook] Fatura ${isFitflow ? 'FitFlow ' : (isFitflowMember ? 'FitFlow Member ' : '')}${invoice.id} já consta como paga.`);
    return;
  }

  // 2. Consulta os detalhes do pagamento no Mercado Pago
  // Se for pagamento de aluno, tenta obter o token do Mercado Pago configurado na própria academia
  let orgToken = null;
  if (isFitflowMember) {
    try {
      const orgRes = await fitflowPool.query(
        'SELECT mercadopago_access_token FROM organizations WHERE id = $1 LIMIT 1',
        [invoice.organization_id]
      );
      orgToken = orgRes.rows[0]?.mercadopago_access_token;
    } catch (e) {
      console.error('[MercadoPago Webhook] Erro ao buscar token da organização:', e.message);
    }
  }

  let paymentDetails = null;
  if (isFitflowMember && orgToken) {
    if (paymentId.startsWith('fake_')) {
      paymentDetails = { payment: { status: 'approved', id: paymentId } };
    } else {
      try {
        const paymentData = await checkPaymentWithToken(paymentId, orgToken);
        if (paymentData) {
          paymentDetails = { payment: paymentData };
        }
      } catch (e) {
        console.error('[MercadoPago Webhook] Erro ao consultar pagamento com token da org:', e.message);
      }
    }
  }

  if (!paymentDetails) {
    paymentDetails = await getPaymentDetails(paymentId, invoice.mp_account_used);
  }

  const payment = paymentDetails?.payment;

  if (!payment) {
    throw new Error(`Não foi possível recuperar dados de pagamento do Mercado Pago.`);
  }

  const status = payment.status;
  console.log(`[MercadoPago Webhook] Status do pagamento: ${status} (FitFlow Subscription: ${isFitflow}, FitFlow Member: ${isFitflowMember})`);

  // Se for mensalidade do aluno do FitFlow, processa e atualiza o membro correspondente
  if (isFitflowMember) {
    if (status === 'approved') {
      await fitflowPool.query(
        "UPDATE payments SET status = 'paid', paid_at = NOW(), updated_at = NOW() WHERE id = $1",
        [invoice.id]
      );
      
      // Se for pagamento de inscrição de evento
      if (invoice.type === 'event') {
        await fitflowPool.query(
          "UPDATE fit_event_registrations SET status = 'paid', updated_at = NOW() WHERE payment_id = $1",
          [invoice.id]
        );
        console.log(`[MercadoPago Webhook] Inscrição de evento para o aluno ${invoice.member_id} marcada como paga (Fatura: ${invoice.id})`);
      } else if (invoice.type === 'monthly' && invoice.reference_month) {
        await ensureNextMonthlyPayment({
          memberId: invoice.member_id,
          fromReferenceMonth: invoice.reference_month,
          organizationId: invoice.organization_id,
        });
        await syncMemberPaymentStatus(invoice.member_id);
        console.log(`[MercadoPago Webhook] Mensalidade do aluno ${invoice.member_id} marcada como paga (Fatura: ${invoice.id})`);
      } else {
        await fitflowPool.query(
          "UPDATE members SET payment_status = 'paid', updated_at = NOW() WHERE id = $1",
          [invoice.member_id]
        );
        console.log(`[MercadoPago Webhook] Pagamento do aluno ${invoice.member_id} marcado como pago (Fatura: ${invoice.id})`);
      }
    } else if (status === 'cancelled' || status === 'rejected') {
      await fitflowPool.query(
        "UPDATE payments SET status = 'cancelled', updated_at = NOW() WHERE id = $1",
        [invoice.id]
      );
      if (invoice.type === 'event') {
        await fitflowPool.query(
          "UPDATE fit_event_registrations SET status = 'cancelled', updated_at = NOW() WHERE payment_id = $1",
          [invoice.id]
        );
      }
      console.log(`[MercadoPago Webhook] Fatura do aluno ${invoice.id} marcada como cancelada.`);
    }
    return;
  }

  // Se for assinatura do FitFlow, processa de forma direta e retorna
  if (isFitflow) {
    if (status === 'approved') {
      await fitflowPool.query(
        "UPDATE fit_invoices SET status = 'paid', paid_at = NOW(), updated_at = NOW() WHERE id = $1",
        [invoice.id]
      );
      if (invoice.plan_name === 'site-addon') {
        await fitflowPool.query(
          "UPDATE organizations SET site_enabled = TRUE WHERE id = $1",
          [invoice.organization_id]
        );
        console.log(`[MercadoPago Webhook] Add-on Site ativado para organização ${invoice.organization_id}`);
      } else if (invoice.plan_name === 'events-addon') {
        await fitflowPool.query(
          "UPDATE organizations SET events_enabled = TRUE WHERE id = $1",
          [invoice.organization_id]
        );
        console.log(`[MercadoPago Webhook] Add-on Eventos ativado para organização ${invoice.organization_id}`);
      } else if (invoice.plan_name === 'sponsors-addon') {
        await fitflowPool.query(
          "UPDATE organizations SET sponsors_enabled = TRUE WHERE id = $1",
          [invoice.organization_id]
        );
        console.log(`[MercadoPago Webhook] Add-on Patrocinadores ativado para organização ${invoice.organization_id}`);
      } else {
        await fitflowPool.query(
          "UPDATE organizations SET platform_plan = $1 WHERE id = $2",
          [invoice.plan_name, invoice.organization_id]
        );
        console.log(`[MercadoPago Webhook] Plano '${invoice.plan_name}' ativado para organização ${invoice.organization_id}`);
      }
    } else if (status === 'cancelled' || status === 'rejected') {
      await fitflowPool.query(
        "UPDATE fit_invoices SET status = 'failed', updated_at = NOW() WHERE id = $1",
        [invoice.id]
      );
      console.log(`[MercadoPago Webhook] Fatura FitFlow ${invoice.id} marcada como falha (Status MP: ${status})`);
    }
    return;
  }
  if (status === 'approved') {
    // 3. Inicia transação no banco para atualizar fatura e renovar/ativar assinatura
    const client = await pool.connect();
    try {
      await client.query('BEGIN');

      // Atualiza o status da fatura para paga
      await client.query(
        `UPDATE gt_invoices 
         SET status = 'paid', paid_at = NOW(), updated_at = NOW() 
         WHERE id = $1`,
        [invoice.id]
      );

      // Busca a última assinatura do cliente
      const subRes = await client.query(
        `SELECT * FROM gt_subscriptions 
         WHERE client_id = $1 
         ORDER BY expires_at DESC LIMIT 1`,
        [invoice.client_id]
      );

      let subscriptionId;
      const now = new Date();

      if (subRes.rows.length > 0) {
        const currentSub = subRes.rows[0];
        let newExpiresAt;

        // Se a assinatura está ativa e ainda não venceu, soma 30 dias à data de expiração existente
        if (currentSub.status === 'active' && new Date(currentSub.expires_at) > now) {
          newExpiresAt = new Date(new Date(currentSub.expires_at).getTime() + 30 * 24 * 60 * 60 * 1000);
        } else {
          // Caso contrário, inicia uma nova vigência de 30 dias a partir de hoje
          newExpiresAt = new Date(now.getTime() + 30 * 24 * 60 * 60 * 1000);
        }

        await client.query(
          `UPDATE gt_subscriptions 
           SET status = 'active', expires_at = $1, updated_at = NOW() 
           WHERE id = $2`,
          [newExpiresAt, currentSub.id]
        );
        subscriptionId = currentSub.id;
      } else {
        // Cria uma nova assinatura se o cliente nunca teve uma
        const expiresAt = new Date(now.getTime() + 30 * 24 * 60 * 60 * 1000);
        const newSubRes = await client.query(
          `INSERT INTO gt_subscriptions (
            id, client_id, plan, status, price_monthly, starts_at, expires_at, created_at, updated_at
          ) VALUES (
            uuid_generate_v4(), $1, 'Premium', 'active', 40.00, $2, $3, NOW(), NOW()
          ) RETURNING id`,
          [invoice.client_id, now, expiresAt]
        );
        subscriptionId = newSubRes.rows[0].id;
      }

      // Vincula o ID da assinatura à fatura
      await client.query(
        'UPDATE gt_invoices SET subscription_id = $1 WHERE id = $2',
        [subscriptionId, invoice.id]
      );

      // Garante que o status do cliente esteja ATIVO no sistema
      await client.query(
        "UPDATE gt_clients SET status = 'active', updated_at = NOW() WHERE id = $1",
        [invoice.client_id]
      );

      await client.query('COMMIT');
      console.log(`[MercadoPago Webhook] Fatura ${invoice.id} paga e Assinatura renovada com sucesso!`);

      // Se a fatura pertence ao BarberFlow, ativa o plano correto no auth_users
      const notes = invoice.notes || '';
      if (notes.startsWith('barberflow:')) {
        const plan = notes.replace('barberflow:', '');
        const PLAN_ENUM = {
          basic:   'AgendaOsPlan.appointmentsOnly',
          premium: 'AgendaOsPlan.allAccess',
        };
        const planEnum = PLAN_ENUM[plan] || 'AgendaOsPlan.allAccess';
        try {
          const clientEmailRes = await pool.query('SELECT email FROM gt_clients WHERE id = $1 LIMIT 1', [invoice.client_id]);
          if (clientEmailRes.rows.length > 0) {
            const clientEmail = clientEmailRes.rows[0].email;
            await pool.query(
              `UPDATE auth_users SET agenda_os_plan = $1,
               agenda_os_paid_until = COALESCE(GREATEST(agenda_os_paid_until, NOW()), NOW()) + INTERVAL '30 days'
               WHERE email = $2`,
              [planEnum, clientEmail]
            );
            console.log(`[MercadoPago Webhook] Plano BarberFlow '${planEnum}' ativado para ${clientEmail}`);
          }
        } catch (planErr) {
          console.error('[MercadoPago Webhook] Erro ao ativar plano BarberFlow:', planErr.message);
        }
      }

      if (notes.startsWith('grillflow:')) {
        const plan = notes.replace('grillflow:', '');
        const GRILL_PLAN_ENUM = {
          basic: 'GrillOsPlan.pdvOnly',
          premium: 'GrillOsPlan.allAccess',
        };
        const planEnum = GRILL_PLAN_ENUM[plan] || 'GrillOsPlan.allAccess';
        try {
          const clientEmailRes = await pool.query('SELECT email FROM gt_clients WHERE id = $1 LIMIT 1', [invoice.client_id]);
          if (clientEmailRes.rows.length > 0) {
            const clientEmail = clientEmailRes.rows[0].email;
            await pool.query(
              `UPDATE auth_users SET grill_os_plan = $1,
               grill_os_paid_until = COALESCE(GREATEST(grill_os_paid_until, NOW()), NOW()) + INTERVAL '30 days'
               WHERE email = $2`,
              [planEnum, clientEmail]
            );
            console.log(`[MercadoPago Webhook] Plano GrillFlow '${planEnum}' ativado para ${clientEmail}`);
          }
        } catch (planErr) {
          console.error('[MercadoPago Webhook] Erro ao ativar plano GrillFlow:', planErr.message);
        }
      }

      // Gera automaticamente a próxima fatura mensal (apenas SentinelaGPS)
      if (!notes.startsWith('barberflow:') && !notes.startsWith('grillflow:')) {
        try {
          await generateNextMonthlyInvoice(invoice.client_id);
          console.log(`[MercadoPago Webhook] Próxima mensalidade gerada para cliente ${invoice.client_id}`);
        } catch (genErr) {
          console.error('[MercadoPago Webhook] Erro ao gerar próxima fatura mensal:', genErr.message);
        }
      }
    } catch (e) {
      await client.query('ROLLBACK');
      console.error('[MercadoPago Webhook] Erro ao aplicar alterações de pagamento aprovado:', e.message);
      throw e;
    } finally {
      client.release();
    }
  } else if (status === 'cancelled' || status === 'rejected') {
    // Atualiza a fatura como falha/cancelada
    await pool.query(
      `UPDATE gt_invoices 
       SET status = 'failed', updated_at = NOW() 
       WHERE id = $1`,
      [invoice.id]
    );
    console.log(`[MercadoPago Webhook] Fatura ${invoice.id} marcada como falha (Status MP: ${status})`);
  }
};
