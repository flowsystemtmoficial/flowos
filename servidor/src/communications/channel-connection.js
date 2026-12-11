import { communicationsPool as db } from './database.js';
import { evolution } from './evolution.js';
import { audit, withConversationLock } from './repository.js';

export const connectChannel = (channel,actor,replace=false,provider=evolution) => withConversationLock(`channel:${channel.id}`,async () => {
  const fresh=(await db.query('SELECT * FROM comm_channels WHERE id=$1',[channel.id])).rows[0];
  let connection;
  try { connection=await provider.connectionState(fresh.instance); }
  catch(err) { if(err.httpStatus!==404) throw err; }
  if ((connection?.instance?.state || connection?.state)==='open' && !replace) {
    await db.query("UPDATE comm_channels SET state='open',updated_at=now() WHERE id=$1",[fresh.id]);
    return {state:'open',code:null,base64:null,message:'O WhatsApp atual já está conectado. Use Trocar WhatsApp para conectar outro número.'};
  }
  if (replace) {
    await db.query("UPDATE comm_channels SET enabled=false,state='switching',updated_at=now() WHERE id=$1",[fresh.id]);
    await db.query("UPDATE comm_messages SET status='cancelled',processed_at=now() WHERE channel_id=$1 AND status='queued'",[fresh.id]);
    await db.query("UPDATE comm_messages SET processed_at=now() WHERE channel_id=$1 AND direction='in' AND processed_at IS NULL",[fresh.id]);
    if ((connection?.instance?.state || connection?.state)==='open') await provider.logout(fresh.instance);
    await audit(fresh,actor,'whatsapp_replacement_requested');
  }
  const result=await provider.connect(fresh.instance);
  const current=await provider.connectionState(fresh.instance).catch(() => ({}));
  const state=current.instance?.state || current.state || 'connecting';
  await db.query('UPDATE comm_channels SET state=$2,enabled=$3,updated_at=now() WHERE id=$1',[fresh.id,state,fresh.enabled]);
  await audit(fresh,actor,'connection_requested');
  return {state,code:result.code || result.qrcode?.code || null,base64:result.base64 || result.qrcode?.base64 || null,
    message:state==='open' ? 'WhatsApp conectado.' : 'Escaneie o QR Code com o WhatsApp que deseja conectar.'};
});
