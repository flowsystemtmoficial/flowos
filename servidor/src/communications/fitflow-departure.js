import { communicationsPool as db } from './database.js';
import { notifyOrgAdmins } from '../fitflow_notifications.js';
import { identifiedMember,findMemberByName,rememberMemberName } from './fitflow-member-name.js';
import { normalizedText } from './fitflow-public.js';
import { queueMessage } from './repository.js';
import { fitflowPool } from '../db_fitflow.js';
import { monthlyReference } from './fitflow-billing-copy.js';
import { enqueueDepartureLabel } from './business-labels.js';
import { notifyDepartureSummary } from './fitflow-departure-summary.js';
import {cancelTrainingMembership} from './fitflow-membership-cancellation.js';

const safeFeedback=value=>String(value).replace(/[\r\n*_`]/g,' ').slice(0,500).trim();
async function departureFeedback(channel,chat,message) {
  const state=chat.business_state;
  if (state.awaitingNotice) {
    await db.query('UPDATE comm_conversations SET business_state=$2 WHERE id=$1',[chat.id,{...state,awaitingNotice:false}]);
    await queueMessage(channel,chat,`${state.memberName}, o administrador ajustou suas mensalidades: ${state.financialSummary}\n\nSe você se sentir à vontade, pode me contar o motivo de não continuar os treinos? Se preferir não responder, escreva *pular*.`,{key:`reply:${message.id}`});
    return true;
  }
  if (state.kind==='departure_reason') {
    const reason=normalizedText(message.body)==='pular'?'Não informado (aluno preferiu pular)':safeFeedback(message.body);
    await db.query('UPDATE comm_conversations SET business_state=$2 WHERE id=$1',[chat.id,{...state,kind:'departure_feedback',reason}]);
    await queueMessage(channel,chat,'Obrigada por me contar. 😊 Como foi sua experiência no CT? Tem algo que você gostou ou acha que podemos melhorar?\n\nSe preferir não responder, tudo bem: escreva *pular*.',{key:`reply:${message.id}`});
    return true;
  }
  const feedback=normalizedText(message.body)==='pular'?'Não informado (aluno preferiu pular)':safeFeedback(message.body);
  await notifyDepartureSummary(channel,chat,state,message,feedback);
  await db.query("UPDATE comm_conversations SET business_state='{}',service_summary=$2,service_status='resolved',followup_due_at=NULL WHERE id=$1",[chat.id,`${state.memberName}: encerramento dos treinos. Motivo: ${state.reason}. Feedback: ${feedback}.`]);
  await queueMessage(channel,chat,'Obrigada pelo seu tempo e por ter treinado com a gente! 🥊 Sua resposta foi registrada e ajuda o CT a melhorar. Respeitamos sua decisão e desejamos tudo de bom. Se quiser voltar no futuro, será um prazer receber você. Até mais! 😊',{key:`reply:${message.id}`});
  return true;
}

export async function handleDeparture(channel,chat,message) {
  if (message.kind!=='text') return false;
  const text=normalizedText(message.body);
  const starting=/^(?:eu )?nao (?:vou|quero|irei) (?:mais treinar|treinar mais)[.!\s]*$/.test(text);
  if (!starting && text!=='menu' && ['departure_reason','departure_feedback'].includes(chat.business_state?.kind)) return departureFeedback(channel,chat,message);
  if (!starting && chat.business_state?.kind!=='departure_name' || text==='menu') return false;
  let member=starting ? await identifiedMember(channel,chat,true) : (await findMemberByName(channel,message.body,true)).member;
  if (starting) {
    const phone=/^55(\d{2})(9?\d{8})@s\.whatsapp\.net$/.exec(chat.remote_jid);
    const digits=phone?.[2].length===9?phone[2].slice(1):phone?.[2];
    const aliases=phone?[`55${phone[1]}${digits}@s.whatsapp.net`,`55${phone[1]}9${digits}@s.whatsapp.net`]:[chat.remote_jid];
    await db.query('UPDATE comm_contacts SET billing_paused=true WHERE channel_id=$1 AND remote_jid=ANY($2::text[])',[channel.id,aliases]);
    await db.query("UPDATE comm_messages SET status='cancelled',processed_at=now() WHERE channel_id=$1 AND conversation_id IN (SELECT id FROM comm_conversations WHERE channel_id=$1 AND remote_jid=ANY($2::text[])) AND source='billing' AND status='queued'",[channel.id,aliases]);
    await db.query("UPDATE comm_conversations SET departed=true,followup_due_at=NULL,service_summary=$2,business_state=$3 WHERE id=$1",[chat.id,'Contato informou que não vai treinar mais. Lembretes pausados; plano e mensalidades preservados.',{kind:'departure_name'}]);
    await enqueueDepartureLabel(channel,chat.id);
  }
  if (!member) {
    await queueMessage(channel,chat,starting ? 'Entendi. Obrigada por avisar! 😊 Pausei os lembretes por aqui. Me diga seu *nome completo*, como está no cadastro, para registrar o pedido para o administrador do CT. Após identificar seu cadastro, registro o encerramento dos treinos. As faturas e o histórico financeiro são preservados.' : 'Não encontrei um cadastro único com esse nome. Confira seu nome completo ou escreva MENU. Seus lembretes continuam pausados.',{key:`reply:${message.id}`});
    return true;
  }
  await rememberMemberName(chat,member);
  await cancelTrainingMembership(channel,member);
  await notifyOrgAdmins({organizationId:channel.organization_id,type:'admin_training_departure',title:'Aluno encerrou os treinos',message:`${member.name} informou pelo WhatsApp que não vai treinar mais. Cadastro inativado e situação do plano registrada como Cancelou. Lembretes pausados. Faturas e histórico financeiro preservados.`,referenceId:message.id});
  const payments=(await fitflowPool.query("SELECT p.* FROM payments p WHERE organization_id=$1 AND member_id=$2 AND type='monthly' AND status IN ('pending','late') AND expected_amount>0 ORDER BY due_date,id",[channel.organization_id,member.id])).rows;
  const pending=payments.length ? `\n\nEncontrei *${payments.length} mensalidade(s) em aberto* no seu cadastro:\n${payments.slice(0,10).map(p=>`• ${monthlyReference(p.reference_month)||'Mês não cadastrado'} — ${(Number(p.expected_amount)/100).toLocaleString('pt-BR',{style:'currency',currency:'BRL'})}`).join('\n')}${payments.length>10?'\nConsulte a lista completa no aplicativo.':''}\nO administrador precisa conferir essas pendências; seu pedido não cancela as faturas automaticamente.` : '\nNão encontrei mensalidades em aberto no sistema.';
  await db.query("UPDATE comm_conversations SET business_state=$3,service_summary=$2,service_status='open' WHERE id=$1",[chat.id,`${member.name} pediu encerramento dos treinos. Administrador notificado; ${payments.length} mensalidades em aberto; lembretes pausados.`,{kind:'departure_reason',memberId:member.id,memberName:member.name}]);
  await queueMessage(channel,chat,`${member.name}, entendi. Obrigada por avisar! 😊 Registrei o encerramento dos treinos, inativei seu cadastro e avisei o administrador. Os lembretes por aqui estão pausados.${pending}\n\nSe você se sentir à vontade, pode me contar o motivo de não continuar os treinos? Sua opinião é importante para o CT. Se preferir, escreva *pular*.`,{key:`reply:${message.id}`});
  return true;
}
