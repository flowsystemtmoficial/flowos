import {fitflowPool} from '../db_fitflow.js';
import {notifyOrgAdmins} from '../fitflow_notifications.js';
import {adminWhatsappRecipients} from './fitflow-admin-whatsapp.js';
import {conversation,queueMessage} from './repository.js';
import {monthlyReference} from './fitflow-billing-copy.js';

const safe=value=>String(value||'').replace(/[\r\n*_`]/g,' ').slice(0,500);
const money=value=>(Number(value)/100).toLocaleString('pt-BR',{style:'currency',currency:'BRL'});
export async function notifyDepartureSummary(channel,chat,state,message,feedback) {
  const member=(await fitflowPool.query('SELECT id,name FROM members WHERE id=$1 AND organization_id=$2',[state.memberId,channel.organization_id])).rows[0];
  if (!member) throw new Error('Aluno do encerramento não encontrado neste CT.');
  const payments=(await fitflowPool.query("SELECT p.* FROM payments p WHERE member_id=$1 AND organization_id=$2 AND type='monthly' AND status IN ('pending','late','cancelled') ORDER BY due_date,id",[member.id,channel.organization_id])).rows;
  const pending=payments.filter(p=>p.status!=='cancelled' && Number(p.expected_amount)>0);
  const cancelled=payments.filter(p=>p.status==='cancelled');
  const body=`🥊 *Aluno informou que não vai treinar mais*\n\n*Aluno:* ${safe(member.name)}\n*WhatsApp:* +${chat.remote_jid.split('@')[0]}\n*Registro:* ${new Date().toLocaleString('pt-BR',{timeZone:channel.timezone})}\n*Status da conversa:* Saiu\n*Motivo:* ${safe(state.reason)||'Não informado'}\n*Feedback sobre o CT:* ${safe(feedback)||'Não informado'}\n\n*Financeiro no momento:* ${pending.length} mensalidade(s) em aberto · ${money(pending.reduce((sum,p)=>sum+Number(p.expected_amount),0))}${pending.length?'\n'+pending.slice(0,10).map(p=>`• ${monthlyReference(p.reference_month)||'Mês não cadastrado'} — ${money(p.expected_amount)} · vence ${p.due_date?new Date(p.due_date).toLocaleDateString('pt-BR',{timeZone:channel.timezone}):'não informado'}`).join('\n'):''}${pending.length>10?'\nOutras pendências estão no financeiro do FitFlow.':''}${cancelled.length?'\n\n*Faturas canceladas no sistema:*\n'+cancelled.slice(-10).map(p=>`• ${monthlyReference(p.reference_month)||'Mês não cadastrado'} — ${money(p.expected_amount)} · ${safe(p.cancel_reason)||'Motivo não registrado'}`).join('\n'):''}${state.financialSummary?'\n\n*Alterações autorizadas pelo administrador:* '+safe(state.financialSummary):''}\n\n*Lembretes neste contato:* pausados.\nA conversa foi encerrada. Cadastro inativado e situação do plano: Cancelou. As faturas e o histórico financeiro foram preservados.`;
  await notifyOrgAdmins({organizationId:channel.organization_id,type:'admin_training_feedback',title:'Resumo de aluno que encerrou os treinos',message:body,referenceId:message.id});
  for(const jid of await adminWhatsappRecipients(channel)) {
    await queueMessage(channel,await conversation(channel,jid),body,{source:'admin_notice',key:`departure-summary:${message.id}:${jid}`});
  }
  return body;
}
