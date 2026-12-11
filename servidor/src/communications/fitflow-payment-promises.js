import {randomUUID} from 'node:crypto';
import {communicationsPool as db} from './database.js';
import {fitflowPool as fit} from '../db_fitflow.js';
import {registeredAdmin,adminWhatsappRecipients} from './fitflow-admin-whatsapp.js';
import {identifiedMember,findMemberByName,rememberMemberName} from './fitflow-member-name.js';
import {normalizedText} from './fitflow-public.js';
import {monthlyReference} from './fitflow-billing-copy.js';
import {conversation,queueMessage,audit} from './repository.js';
import {localClock} from './policies.js';

export const promisesPaymentToday=text=>/\b(?:(?:vou|irei) (?:te )?pagar|vou (?:fazer|efetuar) (?:o )?pagamento)\b.*\bhoje\b|\bpago hoje\b|\bhoje (?:eu )?(?:vou )?pago\b/.test(normalizedText(text));

export async function notifyPromiseAdmin(channel,promise,body,key) {
  for(const jid of await adminWhatsappRecipients(channel)) {
    await queueMessage(channel,await conversation(channel,jid),body,{source:'admin_notice',key:`promise:${promise.id}:${key}:${jid}`});
  }
}

export async function registerPaymentPromise(channel,chat,member,key,now=new Date(),actor='contact') {
  const existing=(await db.query('SELECT * FROM comm_payment_promises WHERE channel_id=$1 AND request_key=$2',[channel.id,key])).rows[0];
  if (existing && (existing.member_id!==member.id || existing.conversation_id!==chat.id)) throw new Error('Promessa já vinculada a outro aluno ou conversa.');
  if (existing) return existing;
  const payments=(await fit.query("SELECT id FROM payments WHERE organization_id=$1 AND member_id=$2 AND type='monthly' AND status IN ('pending','late') AND expected_amount>0",[channel.organization_id,member.id])).rows;
  if (!payments.length) return null;
  const result=await db.query(`INSERT INTO comm_payment_promises(id,channel_id,conversation_id,member_id,payment_ids,due_at,request_key)
    VALUES($1,$2,$3,$4,$5,((($6::timestamptz AT TIME ZONE $7)::date+1)+time '09:00') AT TIME ZONE $7,$8)
    ON CONFLICT(channel_id,member_id,due_at) DO UPDATE SET member_id=EXCLUDED.member_id RETURNING *`,[randomUUID(),channel.id,chat.id,member.id,payments.map(p=>p.id),now,channel.timezone,key]);
  const promise=result.rows[0];
  await db.query("UPDATE comm_payment_promises SET status='cancelled' WHERE channel_id=$1 AND member_id=$2 AND id<>$3 AND status IN ('waiting','queued')",[channel.id,member.id,promise.id]);
  await db.query("UPDATE comm_messages SET status='cancelled',processed_at=now() WHERE channel_id=$1 AND source='billing' AND status='queued' AND payment_id=ANY($2::uuid[])",[channel.id,promise.payment_ids]);
  await audit(channel,actor,'payment_promised_today',{promiseId:promise.id,memberId:member.id,dueAt:promise.due_at});
  return promise;
}

async function promisePayments(channel,promise) {
  return (await fit.query("SELECT id,status,reference_month FROM payments WHERE organization_id=$1 AND member_id=$2 AND id=ANY($3::uuid[]) AND type='monthly'",[channel.organization_id,promise.member_id,promise.payment_ids])).rows;
}

async function recordPaidPromise(channel,promise,member) {
  await notifyPromiseAdmin(channel,promise,`✅ *Pagamento confirmado no sistema*\n\nAluno: ${member.name}\nMensalidades: ${(await promisePayments(channel,promise)).map(p=>monthlyReference(p.reference_month)||'Mês não cadastrado').join(', ')}\n\nO aluno havia informado que pagaria. As faturas acompanhadas agora constam como pagas. O retorno perguntando se pagou foi dispensado.`, 'paid');
  await db.query("UPDATE comm_payment_promises SET status='paid' WHERE id=$1 AND channel_id=$2",[promise.id,channel.id]);
}

export async function paymentPromiseSendAllowed(channel,chat,message,now=new Date()) {
  const id=/^promise:([0-9a-f-]{36}):ask$/.exec(message.dedupe_key||'')?.[1];
  if (!id) return false;
  const promise=(await db.query("SELECT * FROM comm_payment_promises WHERE id=$1 AND channel_id=$2 AND conversation_id=$3 AND status='queued'",[id,channel.id,chat.id])).rows[0];
  const member=await identifiedMember(channel,chat);
  if (!promise || member?.id!==promise.member_id || new Date(promise.due_at)>now || localClock(channel.timezone,now).hour!==9) return false;
  const payments=await promisePayments(channel,promise);
  if (payments.length===promise.payment_ids.length && payments.every(p=>p.status==='paid')) {await recordPaidPromise(channel,promise,member);return false;}
  return payments.some(p=>['pending','late'].includes(p.status));
}

export async function runPaymentPromises(channel,now=new Date()) {
  const tasks=(await db.query("SELECT * FROM comm_payment_promises WHERE channel_id=$1 AND status IN ('waiting','queued') AND due_at<=$2 ORDER BY due_at LIMIT 50",[channel.id,now])).rows;
  for(const promise of tasks) {
    const chat=(await db.query('SELECT * FROM comm_conversations WHERE id=$1 AND channel_id=$2',[promise.conversation_id,channel.id])).rows[0];
    const contact=(await db.query('SELECT opted_out,billing_paused FROM comm_contacts WHERE channel_id=$1 AND remote_jid=$2',[channel.id,chat.remote_jid])).rows[0];
    if (contact?.opted_out || contact?.billing_paused || chat.mode!=='automatic' || chat.departed) {await db.query("UPDATE comm_payment_promises SET status='cancelled' WHERE id=$1",[promise.id]);continue;}
    const member=await identifiedMember(channel,chat);
    if (member?.id!==promise.member_id) {await db.query("UPDATE comm_payment_promises SET status='cancelled' WHERE id=$1",[promise.id]);continue;}
    const payments=await promisePayments(channel,promise);
    if (payments.length===promise.payment_ids.length && payments.every(p=>p.status==='paid')) {await recordPaidPromise(channel,promise,member);continue;}
    if (!payments.some(p=>['pending','late'].includes(p.status))) {await db.query("UPDATE comm_payment_promises SET status='cancelled' WHERE id=$1",[promise.id]);continue;}
    const queued=(await db.query('SELECT status FROM comm_messages WHERE channel_id=$1 AND dedupe_key=$2',[channel.id,`promise:${promise.id}:ask`])).rows[0];
    if (queued && ['sent','delivered','read'].includes(queued.status)) {await db.query("UPDATE comm_payment_promises SET status='asked' WHERE id=$1",[promise.id]);continue;}
    if (queued && ['failed','cancelled','uncertain'].includes(queued.status)) {await db.query("UPDATE comm_payment_promises SET status='cancelled' WHERE id=$1",[promise.id]);continue;}
    if (promise.status!=='waiting' || localClock(channel.timezone,now).hour!==9) continue;
    await queueMessage(channel,chat,`Oi, ${member.name}! Tudo bem? 😊 Você comentou que ia pagar a mensalidade. Conseguiu fazer o pagamento?\n\nSe já pagou, pode me responder “já paguei” para eu conferir com o mestre. Se ainda não conseguiu, me diga “ainda não paguei”.`,{source:'promise_followup',key:`promise:${promise.id}:ask`});
    await db.query("UPDATE comm_payment_promises SET status='queued' WHERE id=$1",[promise.id]);
  }
}

export async function handlePaymentPromise(channel,chat,message) {
  if (message.kind!=='text' || chat.mode!=='automatic' || await registeredAdmin(channel,chat.remote_jid)) return false;
  const text=normalizedText(message.body),state=chat.business_state;
  if (text==='ainda nao paguei') {
    const promise=(await db.query("SELECT * FROM comm_payment_promises WHERE channel_id=$1 AND conversation_id=$2 AND status IN ('queued','asked') ORDER BY due_at DESC LIMIT 1",[channel.id,chat.id])).rows[0];
    const member=await identifiedMember(channel,chat);
    if (!promise || member?.id!==promise.member_id) return false;
    const payments=await promisePayments(channel,promise);
    if (payments.length===promise.payment_ids.length && payments.every(p=>p.status==='paid')) {
      await recordPaidPromise(channel,promise,member);
      await queueMessage(channel,chat,'Conferi aqui e o pagamento das mensalidades acompanhadas já consta confirmado no sistema. Obrigada! 😊',{key:`reply:${message.id}`});
      return true;
    }
    await notifyPromiseAdmin(channel,promise,`📌 ${member.name} respondeu ao acompanhamento e informou que ainda não pagou. A mensalidade continua em aberto no sistema; nenhuma baixa foi feita.`,'not-paid');
    await db.query("UPDATE comm_payment_promises SET status='answered' WHERE id=$1",[promise.id]);
    await queueMessage(channel,chat,'Obrigada por me avisar! 😊 Se quiser consultar a mensalidade ou pegar o Pix, é só escrever mensalidade. Estou por aqui para ajudar.',{key:`reply:${message.id}`});
    return true;
  }
  if (state?.kind==='promise_name' && /\bpaguei\b/.test(text)) return false;
  if (!promisesPaymentToday(text) && state?.kind!=='promise_name' || text==='menu') return false;
  let member=await identifiedMember(channel,chat);
  if (state?.kind==='promise_name' && !promisesPaymentToday(text)) {member=(await findMemberByName(channel,message.body)).member;if(member)await rememberMemberName(chat,member);}
  if (!member) {
    await db.query('UPDATE comm_conversations SET business_state=$2 WHERE id=$1',[chat.id,{kind:'promise_name',requestKey:state?.requestKey||message.id}]);
    await queueMessage(channel,chat,'Tudo bem! 😊 Me diga seu *nome completo*, como está no cadastro, para eu acompanhar a mensalidade correta e falar com você amanhã.',{key:`reply:${message.id}`});return true;
  }
  const promise=await registerPaymentPromise(channel,chat,member,state?.requestKey||message.id,message.created_at||new Date());
  await db.query("UPDATE comm_conversations SET business_state='{}' WHERE id=$1",[chat.id]);
  await queueMessage(channel,chat,promise?'Combinado! 😊 Amanhã às 9h eu volto por aqui para saber se conseguiu pagar. Se o pagamento já estiver confirmado no sistema, aviso o mestre. Obrigada por avisar!':'Não encontrei mensalidades em aberto no seu cadastro. Obrigada por avisar! 😊',{key:`reply:${message.id}`});
  return true;
}
