import {communicationsPool as db,communicationsLocks} from '../../src/communications/database.js';
import {mergeConversationAddresses} from '../../src/communications/conversation-addresses.js';

try {
  const channel=(await db.query("SELECT * FROM comm_channels WHERE id=$1 AND app='fitflow' AND organization_id=$2",['1b16c413-db32-4cd3-9248-fd1cd06d7e6e','133cd55a-1590-4884-9dc6-f442e84d54aa'])).rows[0];
  if(!channel)throw new Error('Canal do CT não encontrado.');
  if((await db.query("SELECT 1 FROM comm_messages WHERE channel_id=$1 AND status='sending' LIMIT 1",[channel.id])).rowCount)throw new Error('Aguarde o término dos envios antes de unificar.');
  const count=async()=>(await db.query('SELECT count(*)::int AS messages,count(*) FILTER(WHERE processed_at IS NULL)::int AS unprocessed FROM comm_messages WHERE channel_id=$1',[channel.id])).rows[0];
  const before=await count(),result=await mergeConversationAddresses(channel),after=await count();
  if(JSON.stringify(before)!==JSON.stringify(after))throw new Error('A contagem de mensagens mudou; conferir a auditoria antes de continuar.');
  console.log(JSON.stringify({channelId:channel.id,...result,before,after}));
} finally {
  await db.end();await communicationsLocks.end();
}
