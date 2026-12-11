import {communicationsPool as db,communicationsLocks} from '../../src/communications/database.js';
import {syncWhatsappHistory,syncWhatsappProfiles} from '../../src/communications/whatsapp-history.js';

try {
  const channel=(await db.query("SELECT * FROM comm_channels WHERE id=$1 AND organization_id=$2 AND app='fitflow'",['1b16c413-db32-4cd3-9248-fd1cd06d7e6e','133cd55a-1590-4884-9dc6-f442e84d54aa'])).rows[0];
  if(!channel || channel.state!=='open')throw new Error('WhatsApp do CT não está conectado.');
  const chats=(await db.query('SELECT id FROM comm_conversations WHERE channel_id=$1 AND merged_into IS NULL',[channel.id])).rows;
  const before=(await db.query('SELECT count(*)::int AS n FROM comm_messages WHERE channel_id=$1 AND processed_at IS NULL',[channel.id])).rows[0].n;
  await syncWhatsappProfiles(channel);
  let imported=0,updated=0;
  for(const chat of chats) {
    const result=await syncWhatsappHistory(channel,chat.id);imported+=result.imported;updated+=result.updated;
  }
  const after=(await db.query('SELECT count(*)::int AS n FROM comm_messages WHERE channel_id=$1 AND processed_at IS NULL',[channel.id])).rows[0].n;
  await db.query("INSERT INTO comm_audit(channel_id,actor,action,details) VALUES($1,'system','whatsapp_history_synced',$2)",[channel.id,{imported,updated,conversations:chats.length,before,after}]);
  console.log(JSON.stringify({conversations:chats.length,imported,updated,unprocessedBefore:before,unprocessedAfter:after}));
} finally {await db.end();await communicationsLocks.end();}
