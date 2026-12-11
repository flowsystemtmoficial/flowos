import {communicationsPool as db} from '../database.js';
import {getBusinessAdapter} from '../adapters.js';
import {queueMessage,scopedConversation,withConversationLock,pauseConversation,audit} from '../repository.js';
import {classifyText} from '../policies.js';
import {openToken,requireInstagram,instagramRecipient} from './config.js';
import {instagramApi} from './api.js';
import {instagramChunks,instagramWindow,requireInstagramReply,refreshInstagram} from './delivery.js';

export const processInstagramIncoming=(channel,message)=>withConversationLock(message.conversation_id,async()=>{
  if((await db.query('SELECT processed_at FROM comm_messages WHERE id=$1',[message.id])).rows[0]?.processed_at)return;
  const chat=await scopedConversation(channel,message.conversation_id);
  channel=(await db.query("SELECT * FROM comm_channels WHERE id=$1 AND provider='instagram'",[channel.id])).rows[0];
  if(!channel){return;}
  const contact=(await db.query('SELECT opted_out FROM comm_contacts WHERE channel_id=$1 AND remote_jid=$2',[channel.id,chat.remote_jid])).rows[0];
  if(classifyText(message.body)==='optout'){
    await db.query('UPDATE comm_contacts SET opted_out=true WHERE channel_id=$1 AND remote_jid=$2',[channel.id,chat.remote_jid]);await pauseConversation(chat.id,'Contato pediu para parar');
  }else if(channel.enabled&&chat.mode==='automatic'&&!contact?.opted_out&&await instagramWindow(channel,chat)){
    const recent=(await db.query("SELECT count(*)::int AS n FROM comm_messages WHERE conversation_id=$1 AND direction='out' AND source='instagram_rules' AND created_at>now()-interval '1 minute'",[chat.id])).rows[0].n;
    if(recent<6){
      const result=await getBusinessAdapter(channel.app).instagramReply?.(channel,chat,message);
      if(result){
        if(result.human)await pauseConversation(chat.id,'Pedido de resposta pelo administrador no Instagram');
        await db.query('UPDATE comm_conversations SET business_state=$2,service_summary=coalesce($3,service_summary),service_status=coalesce($4,service_status),updated_at=now() WHERE id=$1',[chat.id,result.state||chat.business_state||{},result.summary||null,result.status||null]);
        const choices=result.menu?['schedule','plans','app','human','billing','lead'].map((value,index)=>({value:`ig:menu:${value}`,label:['Horários','Planos','Aplicativo','Administrador','Mensalidades','Quero treinar'][index]})):[];
        for(const [index,part] of instagramChunks(result.text).entries())await queueMessage(channel,chat,part,{source:'instagram_rules',key:`ig:reply:${message.id}:${index}`,interactive:choices.length?{choices,page:0}:null});
      }
    }else await pauseConversation(chat.id,'Volume de mensagens: conferir conversa no Instagram');
  }
  await db.query('UPDATE comm_messages SET processed_at=now() WHERE id=$1',[message.id]);
});
export const sendInstagramQueued=(channel,message,api=instagramApi)=>withConversationLock(message.conversation_id,async()=>{
  const fresh=(await db.query("SELECT * FROM comm_channels WHERE id=$1 AND provider='instagram'",[channel.id])).rows[0];
  if(!fresh?.enabled||fresh.state!=='open')return;
  const chat=await scopedConversation(fresh,message.conversation_id);
  const contact=(await db.query('SELECT opted_out FROM comm_contacts WHERE channel_id=$1 AND remote_jid=$2',[fresh.id,chat.remote_jid])).rows[0];
  const cancel=()=>db.query("UPDATE comm_messages SET status='cancelled',processed_at=now() WHERE id=$1 AND status='queued'",[message.id]);
  const handoff=message.source==='instagram_rules'&&chat.pending_reason==='Pedido de resposta pelo administrador no Instagram';
  if(contact?.opted_out||chat.mode==='human'&&message.source!=='manual'&&!handoff)return cancel();
  let account;try{account=await requireInstagramReply(fresh,chat);}catch{return cancel();}
  const counters=(await db.query("SELECT max(processed_at) AS last,count(*) FILTER(WHERE (coalesce(processed_at,created_at) AT TIME ZONE $2)::date=(now() AT TIME ZONE $2)::date)::int AS daily FROM comm_messages WHERE channel_id=$1 AND direction='out' AND status IN ('sent','delivered','read','sending','uncertain')",[fresh.id,fresh.timezone])).rows[0];
  if(counters.daily>=100||counters.last&&Date.now()-new Date(counters.last)<2000)return;
  const claim=(await db.query("UPDATE comm_messages SET status='sending',send_attempts=send_attempts+1 WHERE id=$1 AND status='queued' AND (next_attempt_at IS NULL OR next_attempt_at<=now()) RETURNING send_attempts",[message.id])).rows[0];
  if(!claim)return;
  try{
    const recipient=instagramRecipient(chat.remote_jid,account.account_id),config=requireInstagram();
    const payload={text:message.body};
    const choices=message.interactive?.choices;
    if(choices?.length)payload.quick_replies=choices.slice(0,13).map(choice=>({content_type:'text',title:choice.label.slice(0,20),payload:choice.value}));
    const result=await api.send(openToken(account.token_cipher,config.key),account.account_id,recipient,payload);
    if(!result.message_id)throw new Error('Instagram não confirmou o identificador do envio.');
    await db.query("UPDATE comm_messages SET status=CASE WHEN status='read' THEN 'read' ELSE 'sent' END,provider_id=$2,processed_at=now() WHERE id=$1",[message.id,result.message_id]);
  }catch(error){
    if(error.httpStatus===429&&claim.send_attempts<3)await db.query("UPDATE comm_messages SET status='queued',next_attempt_at=now()+make_interval(secs=>$2) WHERE id=$1 AND status='sending'",[message.id,30*2**(claim.send_attempts-1)]);
    else{
      const definite=[400,401,403,404,422,429].includes(error.httpStatus);
      await db.query("UPDATE comm_messages SET status=$2,processed_at=now() WHERE id=$1 AND status='sending'",[message.id,definite?'failed':'uncertain']);
      if(!definite)await pauseConversation(chat.id,'Envio Instagram incerto: conferir antes de reenviar');
      if(error.providerCode===190){await db.query("UPDATE comm_channels SET enabled=false,state='expired' WHERE id=$1",[fresh.id]);await db.query("UPDATE comm_instagram_accounts SET last_error='Reconecte sua conta Instagram.' WHERE channel_id=$1",[fresh.id]);}
      await audit(fresh,'worker','instagram_send_failed',{messageId:message.id,status:statusCode(error),uncertain:!definite});
    }
  }
});
const statusCode=error=>error.providerCode||error.httpStatus||'unconfirmed';
export const runInstagramChannel=async channel=>{
  if(channel.enabled||channel.state==='open')await refreshInstagram(channel);
  const incoming=(await db.query("SELECT * FROM comm_messages WHERE channel_id=$1 AND direction='in' AND source='instagram' AND processed_at IS NULL ORDER BY created_at LIMIT 20",[channel.id])).rows;
  for(const message of incoming)await processInstagramIncoming(channel,message);
  const outgoing=(await db.query("SELECT * FROM comm_messages WHERE channel_id=$1 AND direction='out' AND status='queued' AND (next_attempt_at IS NULL OR next_attempt_at<=now()) ORDER BY CASE WHEN source='manual' THEN 0 ELSE 1 END,created_at LIMIT 1",[channel.id])).rows;
  for(const message of outgoing)await sendInstagramQueued(channel,message);
};
