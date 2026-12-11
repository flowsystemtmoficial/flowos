import {communicationsPool as db,communicationsLocks} from '../../src/communications/database.js';
import {queueMessage,scopedConversation,withConversationLock,audit} from '../../src/communications/repository.js';

const channelId='1b16c413-db32-4cd3-9248-fd1cd06d7e6e';
const chatId='44a78a70-cd2b-4674-a2ee-0239f5e28a28';
const key='correct-billing-click:5a31040c-73da-4586-94ef-fd6d75076093';
try {
  await withConversationLock(chatId,async()=>{
    const existing=(await db.query('SELECT id,status FROM comm_messages WHERE channel_id=$1 AND dedupe_key=$2',[channelId,key])).rows[0];
    if(existing){console.log(JSON.stringify(existing));return;}
    const channel=(await db.query('SELECT * FROM comm_channels WHERE id=$1',[channelId])).rows[0];
    if(channel?.organization_id!=='133cd55a-1590-4884-9dc6-f442e84d54aa' || !channel.enabled || channel.state!=='open')throw new Error('Canal indisponível; nada enviado.');
    const chat=await scopedConversation(channel,chatId);
    const contact=(await db.query('SELECT opted_out FROM comm_contacts WHERE channel_id=$1 AND remote_jid=$2',[channelId,chat.remote_jid])).rows[0];
    const recent=(await db.query("SELECT 1 FROM comm_messages WHERE channel_id=$1 AND conversation_id=$2 AND direction='in' AND source='whatsapp' AND created_at>now()-interval '24 hours' LIMIT 1",[channelId,chatId])).rowCount;
    if(chat.remote_jid!=='558898419567@s.whatsapp.net' || chat.mode!=='automatic' || chat.business_state?.kind || contact?.opted_out || !recent)throw new Error('Conversa mudou ou contato indisponível; revisar antes do envio.');
    await db.query("UPDATE comm_conversations SET business_state=$2,service_status='open' WHERE id=$1 AND channel_id=$3",[chatId,{kind:'billing_identity'},channelId]);
    const message=await queueMessage(channel,chat,'Desculpe, o botão abriu o menu por engano. Vamos consultar sua mensalidade. 😊\n\nQual é seu nome completo, exatamente como está no cadastro do CT?',{source:'rules',key});
    await audit(channel,'administrator-request','authorized_billing_click_correction',{conversationId:chatId,messageId:message.id});
    console.log(JSON.stringify({id:message.id,status:message.status}));
  });
} finally {await db.end();await communicationsLocks.end();}
