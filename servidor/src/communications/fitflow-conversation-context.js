import {communicationsPool as db} from './database.js';
import {fitflowPool as fit} from '../db_fitflow.js';
import {registeredAdmin} from './fitflow-admin-whatsapp.js';
import {normalizedText} from './fitflow-public.js';
import {queueMessage,audit} from './repository.js';

export const shortPaymentReply=text=>/^(?:(?:foi|paguei) )?(?:ontem(?: (?:a |à |de )?(?:noite|tarde|manha))?|hoje(?: (?:cedo|de manha|a tarde|a noite))?|dia \d{1,2}(?:\/\d{1,2}(?:\/\d{2,4})?)?|\d{1,2}\/\d{1,2}(?:\/\d{2,4})?|sim|ja|ja sim|consegui)[.!\s]*$/.test(normalizedText(text));

export async function handleConversationContext(channel,chat,message,intent) {
  if(message.kind!=='text' || chat.mode!=='automatic' || await registeredAdmin(channel,chat.remote_jid))return false;
  const text=normalizedText(message.body),state=chat.business_state||{};
  const review=(await db.query("SELECT * FROM comm_payment_reviews WHERE channel_id=$1 AND conversation_id=$2 AND status='pending' ORDER BY created_at DESC LIMIT 1",[channel.id,chat.id])).rows[0];
  const promise=(await db.query("SELECT * FROM comm_payment_promises WHERE channel_id=$1 AND conversation_id=$2 AND status='asked' ORDER BY due_at DESC LIMIT 1",[channel.id,chat.id])).rows[0];
  if(['app_check','resolution_check','schedule','lead','departure_reason','departure_feedback','departure_name'].includes(state.kind))return false;
  if((intent==='thanks' || /^(ta certo|entendido|ate mais|ate logo)[.!\s]*$/.test(text)) && (chat.service_status==='resolved' || review || state.kind==='payment_review_name'))return true;
  if(text==='sim' && !promise && (review || chat.service_status==='resolved'))return true;
  if(!shortPaymentReply(text))return false;
  if(!review && !promise && !['billing_wait_receipt','payment_review_name'].includes(state.kind))return false;
  if(promise && !review) {
    const payments=(await fit.query('SELECT status FROM payments WHERE organization_id=$1 AND member_id=$2 AND id=ANY($3::uuid[])',[channel.organization_id,promise.member_id,promise.payment_ids])).rows;
    if(payments.length===promise.payment_ids.length && payments.every(p=>p.status==='paid')) {
      await db.query("UPDATE comm_payment_promises SET status='paid' WHERE id=$1 AND channel_id=$2",[promise.id,channel.id]);
      return true;
    }
  }
  if(state.kind==='payment_review_name') {
    await db.query('UPDATE comm_conversations SET business_state=$2 WHERE id=$1',[chat.id,{...state,claim:`${String(state.claim||'').slice(0,500)}. Informação adicional: ${message.body.slice(0,250)}`}]);
    await queueMessage(channel,chat,'Entendi, você está me contando quando fez o pagamento. 😊 Me diga seu nome completo, como está no cadastro, para eu conferir a mensalidade correta.',{key:`reply:${message.id}`});return true;
  }
  if(review) {
    await db.query('UPDATE comm_payment_reviews SET claim_text=left(claim_text,500)||$2 WHERE id=$1',[review.id,`\nInformação adicional do aluno: ${message.body.slice(0,250)}`]);
    await audit(channel,'contact','payment_review_detail',{reviewId:review.id,conversationId:chat.id,messageId:message.id});
    await queueMessage(channel,chat,'Obrigada pela informação! 😊 Registrei esse detalhe para a conferência. Assim que o pagamento estiver confirmado, aviso por aqui.',{key:`reply:${message.id}`});return true;
  }
  message.contextualPaymentClaim=true;
  await audit(channel,'contact','payment_reply_context',{conversationId:chat.id,messageId:message.id});
  return false;
}

export async function clarifyConversation(channel,chat,message) {
  if(message.kind!=='text' || /atendente|humano|desconto|negoci|contesta|reembolso|cancelar plano/i.test(normalizedText(message.body)))return null;
  const state=chat.business_state||{};
  const financial=['billing_wait_receipt','payment_review_name','promise_name'].includes(state.kind);
  const body=financial?'Você está falando do pagamento da mensalidade? Pode escrever “Já paguei” ou “Ainda não paguei” para eu orientar o próximo passo. 😊':'Você quer saber sobre horários, planos, aplicativo ou mensalidades? Escolha uma opção abaixo ou me conte um pouco mais. 😊';
  await audit(channel,'contact','conversation_clarification',{conversationId:chat.id,messageId:message.id,topic:financial?'pagamento':'geral'});
  await db.query("UPDATE comm_conversations SET service_summary=$2 WHERE id=$1",[chat.id,`Resposta precisa de esclarecimento: ${message.body.slice(0,250)}`]);
  return body;
}
