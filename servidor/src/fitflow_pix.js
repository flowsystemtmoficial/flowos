import { createHash } from 'node:crypto';
import { fitflowPool } from './db_fitflow.js';

export const prepareFitflowPix = async (organizationId,memberId,paymentId,fetchPayment=fetch) => {
  const client=await fitflowPool.connect();
  try {
    await client.query('BEGIN');
    const {rows}=await client.query(`SELECT p.*,m.name AS member_name,m.email AS member_email,m.cpf AS member_cpf,o.mercadopago_access_token
      FROM payments p JOIN members m ON m.id=p.member_id AND m.organization_id=p.organization_id
      JOIN organizations o ON o.id=p.organization_id WHERE p.id=$1 AND p.organization_id=$2 AND ($3::uuid IS NULL OR p.member_id=$3) FOR UPDATE OF p`,[paymentId,organizationId,memberId]);
    const payment=rows[0];
    if (!payment) throw new Error('Mensalidade não encontrada neste CT.');
    const amount=Number(payment.expected_amount)/100;
    if (payment.status==='paid') { await client.query('COMMIT'); return {isPaid:true,amount,type:payment.type}; }
    if (!['pending','late'].includes(payment.status) || !Number.isSafeInteger(Number(payment.expected_amount)) || amount<=0) throw new Error('Cobrança indisponível para pagamento.');
    const token=String(payment.mercadopago_access_token || '').trim();
    if (!token || /fake/i.test(token)) throw new Error('O CT precisa conectar uma conta Mercado Pago válida para gerar Pix.');
    const recent=payment.updated_at && Date.now()-new Date(payment.updated_at)<30*60*1000;
    let qrCode=payment.mercadopago_qr_code,base64=payment.mercadopago_qr_code_base64,ticket=payment.mercadopago_ticket_url;
    if (!recent || !qrCode || !base64 || /fake/.test(String(payment.mercadopago_payment_id)+qrCode+base64)) {
      const key=createHash('sha256').update(`fitflow:${payment.id}:${payment.expected_amount}:${payment.mercadopago_payment_id || 'initial'}`).digest('hex');
      const response=await fetchPayment('https://api.mercadopago.com/v1/payments',{method:'POST',signal:AbortSignal.timeout(20000),headers:{Authorization:`Bearer ${token}`,'Content-Type':'application/json','X-Idempotency-Key':key},body:JSON.stringify({
        notification_url:'https://api.fgaos.com.br/webhook/mercadopago',transaction_amount:amount,description:`${payment.type==='monthly' ? 'Mensalidade' : 'Pagamento'} ${payment.reference_month || ''} - FitFlow`,payment_method_id:'pix',external_reference:payment.id,
        payer:{email:payment.member_email || 'aluno@fitflow.com.br',first_name:payment.member_name.split(' ')[0],last_name:payment.member_name.split(' ').slice(1).join(' ') || 'FitFlow',...(payment.member_cpf ? {identification:{type:'CPF',number:payment.member_cpf.replace(/\D/g,'')}} : {})},
      })});
      if (!response.ok) throw new Error(`Não foi possível gerar Pix no Mercado Pago (${response.status}).`);
      const data=await response.json(),transaction=data.point_of_interaction?.transaction_data;
      qrCode=transaction?.qr_code; base64=transaction?.qr_code_base64; ticket=transaction?.ticket_url;
      if (!data.id || !qrCode || !base64 || !String(qrCode).startsWith('000201')) throw new Error('O provedor não retornou um QR Code Pix válido.');
      await client.query(`UPDATE payments SET mercadopago_payment_id=$1,mercadopago_qr_code=$2,mercadopago_qr_code_base64=$3,mercadopago_ticket_url=$4,payment_method='pix',updated_at=now() WHERE id=$5 AND organization_id=$6`,[String(data.id),qrCode,base64,ticket || null,payment.id,organizationId]);
    }
    await client.query('COMMIT');
    return {isPaid:false,isDynamic:true,amount,type:payment.type,pixQrCode:qrCode,pixCopiaECola:qrCode,mercadopagoQrCode:qrCode,mercadopagoQrCodeBase64:base64,mercadopagoTicketUrl:ticket || null};
  } catch(err) { await client.query('ROLLBACK'); throw err; }
  finally {client.release();}
};
