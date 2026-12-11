import {createHash} from 'node:crypto';
import {fitflowPool as fit} from '../db_fitflow.js';
import {communicationsPool as db} from './database.js';
import {monthlyReference} from './fitflow-billing-copy.js';
import {adminWhatsappRecipients} from './fitflow-admin-whatsapp.js';
import {conversation,queueMessage} from './repository.js';
import {notifyOrgAdmins} from '../fitflow_notifications.js';

const safe=value=>String(value||'').replace(/[\r\n*_`]/g,' ').slice(0,250);
const money=value=>(Number(value)/100).toLocaleString('pt-BR',{style:'currency',currency:'BRL'});
const normalized=value=>String(value||'').normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase();

export async function dailyReport(channel,day) {
  const bounds=[channel.id,day,channel.timezone];
  const window="created_at > (($2::date - 1 + time '18:00') AT TIME ZONE $3) AND created_at <= (($2::date + time '18:00') AT TIME ZONE $3)";
  const members=(await fit.query('SELECT id,name FROM members WHERE organization_id=$1',[channel.organization_id])).rows;
  const names=new Map(members.map(m=>[m.id,safe(m.name)]));
  const paid=(await fit.query(`SELECT p.* FROM payments p WHERE organization_id=$1 AND status='paid'
    AND paid_at > (($2::date - 1 + time '18:00') AT TIME ZONE $3)
    AND paid_at <= (($2::date + time '18:00') AT TIME ZONE $3) ORDER BY paid_at,id`,[channel.organization_id,day,channel.timezone])).rows;
  const chats=(await db.query(`SELECT c.*,ct.member_id FROM comm_conversations c LEFT JOIN comm_contacts ct
    ON ct.channel_id=c.channel_id AND ct.remote_jid=c.remote_jid WHERE c.channel_id=$1`,[channel.id])).rows;
  const byChat=new Map(chats.map(c=>[c.id,c]));
  for(const c of chats)if(c.merged_into && byChat.has(c.merged_into))byChat.set(c.id,byChat.get(c.merged_into));
  const memberOf=chat=>chat?.app_identity?.memberId || chat?.member_id || chat?.business_state?.memberId;
  const who=chat=>names.get(memberOf(chat)) || `Contato +${safe(chat?.remote_jid?.split('@')[0])}`;
  const inbound=(await db.query(`SELECT * FROM comm_messages WHERE channel_id=$1 AND direction='in'
    AND source IN ('whatsapp','whatsapp_disabled') AND ${window} ORDER BY created_at,id`,bounds)).rows;
  const reminders=(await db.query(`SELECT conversation_id,max(coalesce(processed_at,created_at)) AS sent_at FROM comm_messages
    WHERE channel_id=$1 AND source='billing' AND status IN ('sent','delivered','read')
    AND coalesce(processed_at,created_at) > (($2::date - 1 + time '18:00') AT TIME ZONE $3)
    AND coalesce(processed_at,created_at) <= (($2::date + time '18:00') AT TIME ZONE $3) GROUP BY conversation_id`,bounds)).rows;
  const sameStudent=(first,second)=>first===second || Boolean(memberOf(byChat.get(first)) && memberOf(byChat.get(first))===memberOf(byChat.get(second)));
  const unanswered=reminders.filter(r=>!inbound.some(m=>sameStudent(m.conversation_id,r.conversation_id) && m.created_at>=r.sent_at))
    .map(r=>who(byChat.get(r.conversation_id)));
  const audit=(await db.query(`SELECT * FROM comm_audit WHERE channel_id=$1 AND ${window} ORDER BY created_at,id`,bounds)).rows;
  const adjusted=audit.filter(a=>a.action==='departure_invoices_adjusted' && names.has(a.details?.memberId));
  const left=new Map();
  for(const m of inbound) {
    if (!/nao (?:vou|quero|irei) (?:mais )?treinar|parei de treinar|vou parar de treinar|^nao (?:vou|quero) mais[.! ]*$/.test(normalized(m.body).trim())) continue;
    const chat=byChat.get(m.conversation_id);
    left.set(memberOf(chat)||m.conversation_id,`${who(chat)}${chat?.service_summary?` — ${safe(chat.service_summary)}`:''}`);
  }
  for(const a of adjusted) left.set(a.details.memberId,`${names.get(a.details.memberId)} — saída registrada pelo administrador`);
  const cancelled=audit.filter(a=>a.action==='membership_cancelled_whatsapp' && names.has(a.details?.memberId));
  for(const a of cancelled) if(!left.has(a.details.memberId))left.set(a.details.memberId,`${names.get(a.details.memberId)} — cadastro inativado; Cancelou`);
  const adjustments=adjusted.map(a=>`${names.get(a.details.memberId)} — ${a.details.deleted?'fatura excluída; ':''}${a.details.cancelled?'fatura cancelada; ':''}${safe(a.details.reason)||'ajuste autorizado'}`);
  for(const a of cancelled)adjustments.push(`${names.get(a.details.memberId)} — cadastro inativado; situação Cancelou; faturas preservadas`);
  const reviews=(await db.query(`SELECT * FROM comm_payment_reviews WHERE channel_id=$1 AND status='pending'
    AND created_at <= (($2::date + time '18:00') AT TIME ZONE $3)`,bounds)).rows;
  const promises=(await db.query(`SELECT * FROM comm_payment_promises WHERE channel_id=$1 AND ${window}`,bounds)).rows;
  const observations=reviews.filter(r=>names.has(r.member_id)).map(r=>`${names.get(r.member_id)} — pagamento em conferência: ${safe(r.claim_text)}`);
  for(const p of promises) if(names.has(p.member_id)) observations.push(`${names.get(p.member_id)} — prometeu pagar; acompanhamento ${new Date(p.due_at).toLocaleString('pt-BR',{timeZone:channel.timezone})}; situação: ${p.status==='paid'?'pago no sistema':p.status==='cancelled'?'acompanhamento cancelado':'aguardando acompanhamento'}`);
  const active=new Set(inbound.map(m=>m.conversation_id));
  for(const c of chats) if(!c.merged_into && active.has(c.id) && names.has(memberOf(c)) && c.service_summary) observations.push(`${who(c)} — ${safe(c.service_summary)}`);
  const failures=(await db.query(`SELECT * FROM comm_messages WHERE channel_id=$1 AND direction='out' AND status IN ('failed','uncertain')
    AND coalesce(processed_at,created_at) > (($2::date - 1 + time '18:00') AT TIME ZONE $3)
    AND coalesce(processed_at,created_at) <= (($2::date + time '18:00') AT TIME ZONE $3)`,bounds)).rows;
  const deliveryIssues=failures.map(m=>`${who(byChat.get(m.conversation_id))} — ${m.status==='uncertain'?'envio sem confirmação; conferir antes de reenviar':'falha de entrega'}`);
  const unrecognized=audit.filter(a=>['conversation_clarification','conversation_button_unavailable'].includes(a.action))
    .map(a=>`${who(byChat.get(a.details?.conversationId))} — ${a.action==='conversation_button_unavailable'?'botão indisponível':'resposta precisa de esclarecimento'}`);
  const pendingReviews=reviews.filter(r=>names.has(r.member_id)).map(r=>`${names.get(r.member_id)} — ${safe(r.claim_text)}`);
  const stalled=(await db.query(`SELECT p.* FROM comm_payment_promises p JOIN comm_conversations c ON c.id=p.conversation_id
    JOIN comm_contacts ct ON ct.channel_id=p.channel_id AND ct.remote_jid=c.remote_jid
    WHERE p.channel_id=$1 AND p.status IN ('waiting','queued','asked','answered') AND NOT c.departed AND NOT ct.opted_out AND NOT ct.billing_paused
    AND p.due_at <= (($2::date + time '18:00') AT TIME ZONE $3)`,bounds)).rows;
  const openPayments=(await fit.query("SELECT id FROM payments WHERE organization_id=$1 AND status IN ('pending','late')",[channel.organization_id])).rows;
  const openIds=new Set(openPayments.map(p=>p.id));
  const stalledFollowups=stalled.filter(p=>names.has(p.member_id) && p.payment_ids.some(id=>openIds.has(id)))
    .map(p=>`${names.get(p.member_id)} — ${reviews.some(r=>r.member_id===p.member_id)?'respondeu; pagamento em conferência':p.status==='asked'?'aguarda resposta ao acompanhamento':p.status==='answered'?'respondeu; pagamento ainda não confirmado':'acompanhamento aguardando envio'}`);
  return {paid:paid.filter(p=>names.has(p.member_id)).map(p=>({name:names.get(p.member_id),amount:Number(p.paid_amount??p.expected_amount),reference:monthlyReference(p.reference_month)||p.type,notes:safe(p.notes)})),
    unanswered:[...new Set(unanswered)],left:[...left.values()],adjustments,observations:[...new Set(observations)],
    deliveryIssues:[...new Set(deliveryIssues)],unrecognized:[...new Set(unrecognized)],pendingReviews,stalledFollowups:[...new Set(stalledFollowups)]};
}

export function reportParts(day,report) {
  const section=(title,items)=>[`\n*${title} (${items.length})*`,...(items.length?items.map(item=>`• ${item}`):['Nenhum registro.'])];
  const lines=[`📋 *Relatório diário — ${day.split('-').reverse().join('/')}*`,`Últimas 24h até as 18h · horário do CT`,
    ...section('Pagamentos confirmados',report.paid.map(p=>`${p.name} — ${p.reference} · ${money(p.amount)}${p.notes?` · ${p.notes}`:''}`)),
    ...section('Sem resposta ao lembrete',report.unanswered),...section('Não vão mais treinar',report.left),
    ...section('Alunos com ajustes',report.adjustments),...section('Observações',report.observations),
    ...section('Pagamentos em conferência',report.pendingReviews||[]),...section('Falhas de entrega',report.deliveryIssues||[]),
    ...section('Respostas para esclarecer',report.unrecognized||[]),...section('Acompanhamentos pendentes',report.stalledFollowups||[])];
  const parts=[];let text='';
  for(const line of lines) {if(text.length+line.length+1>3200){parts.push(text);text='';}text+=(text?'\n':'')+line;}
  if(text)parts.push(text);
  return parts.map((part,index)=>parts.length>1?`📋 Parte ${index+1}/${parts.length}\n${part}`:part);
}

export async function notifyDailyReport(channel,day,summary) {
  const parts=reportParts(day,summary.report);
  for(const jid of await adminWhatsappRecipients(channel)) {
    const chat=await conversation(channel,jid);
    for(const [index,body] of parts.entries()) await queueMessage(channel,chat,body,{source:'admin_notice',key:`digest:${day}:${jid}:${index}`});
  }
  const hash=createHash('sha256').update(`digest:${channel.id}:${day}`).digest('hex');
  const referenceId=`${hash.slice(0,8)}-${hash.slice(8,12)}-${hash.slice(12,16)}-${hash.slice(16,20)}-${hash.slice(20,32)}`;
  return notifyOrgAdmins({organizationId:channel.organization_id,type:'communications_digest',title:'Relatório diário da recepção',referenceId,sendPush:true,message:parts.join('\n\n')});
}
