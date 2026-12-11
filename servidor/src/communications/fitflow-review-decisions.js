import {communicationsPool as db} from './database.js';
import {fitflowPool as fit} from '../db_fitflow.js';
import {ensureNextMonthlyPayment,syncMemberPaymentStatus} from '../fitflow_billing_helpers.js';
import {registeredAdmin} from './fitflow-admin-whatsapp.js';
import {monthlyReference} from './fitflow-billing-copy.js';
import {queueMessage,scopedConversation,withConversationLock,audit} from './repository.js';

export const reviewButtons=id=>({choices:[{label:'Confirmar',value:`CONFIRMAR PAGAMENTO ${id}`},{label:'Não pagou',value:`NAO PAGOU ${id}`}],page:0});

async function settlePayment(channel,review,paymentId,admin) {
  const client=await fit.connect();
  let payment;
  try {
    await client.query('BEGIN');
    payment=(await client.query("SELECT * FROM payments WHERE id=$1 AND organization_id=$2 AND member_id=$3 AND type='monthly' FOR UPDATE",[paymentId,channel.organization_id,review.member_id])).rows[0];
    if (!payment || !['pending','late','paid'].includes(payment.status) || Number(payment.expected_amount)<=0) throw new Error('Mensalidade não está disponível para confirmação.');
    if (payment.status!=='paid') await client.query("UPDATE payments SET status='paid',paid_amount=expected_amount,payment_method='other',paid_at=now(),updated_at=now(),notes=concat_ws(E'\n',nullif(notes,''),$4::text) WHERE id=$1 AND organization_id=$2 AND member_id=$3",[paymentId,channel.organization_id,review.member_id,`Recebimento confirmado pelo administrador ${admin.email} via WhatsApp. Conferência ${review.id}. Data alegada pelo aluno não validada automaticamente.`]);
    await client.query('COMMIT');
  } catch(error) {await client.query('ROLLBACK');throw error;}
  finally {client.release();}
  if (payment.reference_month) await ensureNextMonthlyPayment({memberId:review.member_id,fromReferenceMonth:payment.reference_month,organizationId:channel.organization_id});
  await syncMemberPaymentStatus(review.member_id);
  return payment;
}

async function reviewLock(id,client,callback) {
  if (!client) return withConversationLock(`payment-review:${id}`,callback);
  await client.query('SELECT pg_advisory_lock(hashtextextended($1,0))',[`payment-review:${id}`]);
  try {return await callback();}
  finally {await client.query('SELECT pg_advisory_unlock(hashtextextended($1,0))',[`payment-review:${id}`]);}
}

export async function decidePaymentReview(channel,chat,message,id,decision,paymentId,lockClient) {
  const admin=await registeredAdmin(channel,chat.remote_jid);
  if (!admin) return true;
  return reviewLock(id,lockClient,async()=>{
    const reply=(text,interactive)=>queueMessage(channel,chat,text,{source:'admin',key:`reply:${message.id}`,interactive});
    const review=(await db.query('SELECT * FROM comm_payment_reviews WHERE id=$1 AND channel_id=$2',[id,channel.id])).rows[0];
    if (!review) {await reply('Conferência não encontrada neste CT.');return true;}
    if (review.status!=='pending') {await reply('Essa conferência já foi concluída. Nenhuma nova alteração foi feita.');return true;}
    const payments=(await fit.query("SELECT id,reference_month,expected_amount,status FROM payments WHERE organization_id=$1 AND member_id=$2 AND id=ANY($3::uuid[]) AND type='monthly'",[channel.organization_id,review.member_id,review.payment_ids])).rows;
    if (decision==='confirm' && !paymentId && payments.length>1) {
      await reply('Qual mensalidade você confirma que recebeu? A escolha dará baixa somente nessa fatura.',{choices:payments.filter(p=>['pending','late','paid'].includes(p.status)).map(p=>({label:`${monthlyReference(p.reference_month)||'Mensalidade'} · R$${Number(p.expected_amount)/100}`.slice(0,20),value:`CONFIRMAR PAGAMENTO ${id} ${p.id}`})),page:0});
      return true;
    }
    const selected=payments.find(p=>p.id===(paymentId||payments[0]?.id));
    if (decision==='confirm' && (!selected || !review.payment_ids.includes(selected.id) || !['pending','late','paid'].includes(selected.status))) {await reply('Mensalidade não encontrada ou indisponível. Confira o financeiro; nenhuma baixa foi feita.');return true;}
    if (decision==='reject' && payments.some(p=>p.status==='paid')) {await reply('Há pagamento confirmado no sistema para essa conferência. Não desfiz nenhuma baixa. Confira o financeiro antes de informar que não pagou.');return true;}
    const student=await scopedConversation(channel,review.conversation_id);
    const member=(await fit.query('SELECT name FROM members WHERE id=$1 AND organization_id=$2',[review.member_id,channel.organization_id])).rows[0];
    if (!member) throw new Error('Aluno da conferência não encontrado neste CT.');
    if (decision==='confirm') await settlePayment(channel,review,selected.id,admin);
    const status=decision==='confirm'?'confirmed':'rejected';
    await db.query("UPDATE comm_payment_reviews SET status=$3,confirmed_by=$4,confirmed_at=now(),confirmed_payment_ids=$5 WHERE id=$1 AND channel_id=$2",[id,channel.id,status,admin.id,decision==='confirm'?[selected.id]:[]]);
    const body=decision==='confirm'
      ? `${member.name}, o mestre confirmou seu pagamento${monthlyReference(selected.reference_month)?` de ${monthlyReference(selected.reference_month)}`:''} e sua mensalidade foi atualizada no sistema! ✅\n\nDesculpe pelo lembrete e pela confusão. Obrigada por avisar e pela paciência! Bons treinos! 🥊`
      : `${member.name}, o mestre conferiu e ainda não localizou esse pagamento. Você pode enviar o comprovante por aqui para verificarmos? 😊\n\nPor enquanto, a mensalidade continua em aberto. Se precisar consultar ou pagar, escreva *mensalidade*.`;
    await queueMessage(channel,student,body,{source:'payment_review_notice',key:`payment-review:${id}:${status}`});
    await db.query("UPDATE comm_conversations SET pending_reason=NULL,service_status=$2,service_summary=$3 WHERE id=$1 AND pending_reason='Conferência de pagamento com o mestre'",[student.id,decision==='confirm'?'resolved':'open',decision==='confirm'?'Pagamento confirmado pelo administrador via WhatsApp.':'Administrador informou que não localizou o pagamento; solicitado comprovante.']);
    await audit(channel,admin.email,`payment_review_${status}`,{reviewId:id,paymentIds:decision==='confirm'?[selected.id]:review.payment_ids});
    await reply(decision==='confirm'?'Pagamento registrado no FitFlow. O agradecimento ao aluno foi colocado na fila de envio.':'Conferência encerrada como não pago. A mensalidade foi preservada e a orientação ao aluno está na fila de envio.');
    return true;
  });
}
