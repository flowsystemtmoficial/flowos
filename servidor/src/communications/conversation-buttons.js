import {communicationsPool as db} from './database.js';
import {sameWhatsappAddress} from './whatsapp-addresses.js';

export async function resolveConversationButton(channel,chat,message,click) {
  const source=(await db.query(`SELECT m.*,c.remote_jid,c.merged_into,c.app_identity FROM comm_messages m JOIN comm_conversations c ON c.id=m.conversation_id AND c.channel_id=m.channel_id
    WHERE m.id=$1 AND m.channel_id=$2 AND m.direction='out' AND m.status IN ('sent','delivered','read')`,[click[2],channel.id])).rows[0];
  if(!source || !sameWhatsappAddress(chat.remote_jid,source.remote_jid) || !Array.isArray(source.interactive?.choices))return null;
  if(source.app_identity?.memberId && chat.app_identity?.memberId && source.app_identity.memberId!==chat.app_identity.memberId)return null;
  const index=Number(click[3]),choices=source.interactive.choices;
  if(click[1]==='page' && index>=Math.ceil(choices.length/2) || click[1]==='pick' && !choices[index])return null;
  const latest=(await db.query("SELECT id FROM comm_messages WHERE channel_id=$1 AND conversation_id=$2 AND direction='out' AND interactive IS NOT NULL AND status<>'cancelled' ORDER BY created_at DESC LIMIT 1",[channel.id,chat.id])).rows[0];
  if(source.id===latest?.id)return source;
  const value=click[1]==='pick'?choices[index].value:null;
  const age=new Date(message.created_at||Date.now())-new Date(source.created_at);
  if(source.source==='billing' && age<=7*86400000 && ['5','não vou treinar mais'].includes(value))return source;
  if(source.source==='promise_followup' && ['Já paguei','ainda não paguei'].includes(value)) {
    const id=/^promise:([0-9a-f-]{36}):ask$/.exec(source.dedupe_key||'')?.[1];
    if(id && (await db.query("SELECT 1 FROM comm_payment_promises WHERE id=$1 AND channel_id=$2 AND conversation_id=$3 AND status IN ('queued','asked')",[id,channel.id,chat.id])).rowCount)return source;
  }
  if(source.source==='admin_notice' && /^(?:(?:CONFERIR|CONFIRMAR) PAGAMENTO|NAO PAGOU) [0-9a-f-]{36}(?: [0-9a-f-]{36})?$/.test(value||''))return source;
  const operation=/^adminmember:(create|inactivate):([0-9a-f-]{36})$/.exec(value||'');
  if(operation && chat.business_state?.operationId===operation[2] && (await db.query("SELECT 1 FROM comm_admin_member_operations WHERE id=$1 AND channel_id=$2 AND conversation_id=$3 AND status='draft'",[operation[2],channel.id,chat.id])).rowCount)return source;
  if(value==='pular' && ['departure_reason','departure_feedback'].includes(chat.business_state?.kind))return source;
  if(age<=7*86400000 && source.source==='rules' && ['app_check','resolution_check'].includes(chat.business_state?.kind) && ['SIM','NÃO'].includes(value))return source;
  return null;
}
