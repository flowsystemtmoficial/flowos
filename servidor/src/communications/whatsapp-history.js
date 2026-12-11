import {randomUUID} from 'node:crypto';
import {communicationsPool as db} from './database.js';
import {evolution} from './evolution.js';
import {normalizeEvent} from './policies.js';
import {whatsappAddresses,sameWhatsappAddress} from './whatsapp-addresses.js';
import {withConversationTransaction,scopedConversation} from './repository.js';

const profileRefresh=new Map();
const contentOf=message=>{
  let content=message||{};
  for(let depth=0;depth<5;depth++) {
    const wrapped=content.viewOnceMessage?.message || content.viewOnceMessageV2?.message || content.ephemeralMessage?.message || content.documentWithCaptionMessage?.message;
    if(!wrapped)break;content=wrapped;
  }
  return content;
};
export function whatsappDisplayButtons(record) {
  const buttons=contentOf(record.message).interactiveMessage?.nativeFlowMessage?.buttons||[];
  return buttons.flatMap(button=>{try{const value=JSON.parse(button.buttonParamsJson).display_text;return typeof value==='string'?[value.slice(0,80)]:[];}catch{return [];}}).slice(0,10);
}
export function whatsappDisplayBody(record) {
  const content=contentOf(record.message);
  let selection;
  try{selection=JSON.parse(content.interactiveResponseMessage?.nativeFlowResponseMessage?.paramsJson||'{}').display_text;}catch{}
  return String(content.interactiveMessage?.body?.text || content.conversation || content.extendedTextMessage?.text ||
    content.imageMessage?.caption || content.documentMessage?.caption || content.buttonsResponseMessage?.selectedDisplayText ||
    content.templateButtonReplyMessage?.selectedDisplayText || content.listResponseMessage?.title || selection || '').slice(0,4000);
}
export async function syncWhatsappProfiles(channel,provider=evolution,now=Date.now()) {
  if(channel.state!=='open' || now-(profileRefresh.get(channel.id)||0)<300000)return;
  profileRefresh.set(channel.id,now);
  const contacts=await provider.contacts(channel.instance);
  if(!Array.isArray(contacts))throw new Error('Lista de contatos indisponível.');
  const chats=(await db.query('SELECT id,remote_jid FROM comm_conversations WHERE channel_id=$1 AND merged_into IS NULL',[channel.id])).rows;
  for(const chat of chats) {
    const contact=contacts.find(c=>c.remoteJid===chat.remote_jid && c.profilePicUrl)||contacts.find(c=>sameWhatsappAddress(c.remoteJid,chat.remote_jid) && c.profilePicUrl)||contacts.find(c=>sameWhatsappAddress(c.remoteJid,chat.remote_jid));
    if(!contact)continue;
    const url=typeof contact.profilePicUrl==='string' && contact.profilePicUrl.startsWith('https://')?contact.profilePicUrl:null;
    await db.query('UPDATE comm_conversations SET profile_picture_url=$2,contact_name=$3 WHERE id=$1 AND channel_id=$4',[chat.id,url,String(contact.pushName||'').slice(0,120)||null,channel.id]);
  }
}
export async function syncWhatsappHistory(channel,id,provider=evolution) {
  const chat=await scopedConversation(channel,id);
  const results=await Promise.all(whatsappAddresses(chat.remote_jid).map(jid=>provider.messages(channel.instance,jid)));
  const records=results.flatMap(result=>result?.messages?.records||[]);
  let imported=0,updated=0;
  await withConversationTransaction(chat.id,async client=>{
    for(const record of records) {
      const event=normalizeEvent({event:'MESSAGES_UPSERT',data:record});
      if(event.ignored || !sameWhatsappAddress(event.jid,chat.remote_jid))continue;
      const timestamp=Number(record.messageTimestamp),date=timestamp>0?new Date(timestamp*1000):null;
      if(!date || !Number.isFinite(date.getTime()))continue;
      let display=whatsappDisplayBody(record)||event.body;
      const click=/^fga:pick:([0-9a-f-]{36}):(\d{1,3})$/.exec(display);
      if(click) {
        const original=(await client.query('SELECT interactive FROM comm_messages WHERE id=$1 AND channel_id=$2 AND conversation_id=$3',[click[1],channel.id,chat.id])).rows[0];
        display=original?.interactive?.choices?.[Number(click[2])]?.label||'Opção selecionada';
      }
      if(/^fga:page:/.test(display))display='Mais opções';
      const buttons=JSON.stringify(whatsappDisplayButtons(record));
      const status=record.key.fromMe ? record.MessageUpdate?.some(s=>s.status==='READ')?'read':record.MessageUpdate?.some(s=>s.status==='DELIVERY_ACK')?'delivered':'sent':'received';
      const found=await client.query(`UPDATE comm_messages SET display_body=$3,provider_timestamp=$4,display_buttons=$6 WHERE channel_id=$1 AND provider_id=$2 AND conversation_id=$5 RETURNING id`,[channel.id,event.providerId,display,date,chat.id,buttons]);
      if(found.rowCount){updated++;continue;}
      const inserted=await client.query(`INSERT INTO comm_messages(id,channel_id,conversation_id,provider_id,direction,kind,body,display_body,status,source,created_at,processed_at,provider_timestamp,provider_jid,media_reference,display_buttons)
        VALUES($1,$2,$3,$4,$5,$6,$7,$7,$8,'whatsapp_history',$9,now(),$9,$10,$11,$12) ON CONFLICT DO NOTHING RETURNING id`,
        [randomUUID(),channel.id,chat.id,event.providerId,event.fromMe?'out':'in',event.kind,display,status,date,event.jid,event.media,buttons]);
      imported+=inserted.rowCount;
    }
  });
  return {imported,updated};
}
