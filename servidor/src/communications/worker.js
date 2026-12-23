import PgBoss from 'pg-boss';
import { communicationsPool as db, communicationsLocks, migrateCommunications } from './database.js';
import { evolution } from './evolution.js';
import { processIncoming, sendQueued } from './processor.js';
import { runChannelSchedule } from './scheduler.js';
import { fitflowPool } from '../db_fitflow.js';
import { initializeWorkerNotifications } from './worker-notifications.js';
import { recordWorkerHealth } from './monitoring.js';
import { reconcileConnection } from './connection-monitor.js';
import { syncDepartureLabels } from './business-labels.js';
import {syncWhatsappProfiles} from './whatsapp-history.js';
import {registeredAdmin} from './fitflow-admin-whatsapp.js';
import {runInstagramChannel} from './instagram/processor.js';

await migrateCommunications();
await initializeWorkerNotifications();
const boss = new PgBoss({ connectionString: process.env.COMMUNICATIONS_DATABASE_URL, max: 1 });
boss.on('error',err => console.error('[Comunicação fila]',err.message));
await boss.start();
await boss.createQueue('communications-tick', { policy:'singleton' });
await db.query("UPDATE comm_messages SET status='uncertain',processed_at=now() WHERE status='sending'");
await db.query(`UPDATE comm_conversations SET mode='human',pending_reason='Envio interrompido: conferir no WhatsApp'
  WHERE id IN (SELECT conversation_id FROM comm_messages WHERE status='uncertain')`);
await boss.work('communications-tick', { batchSize: 1 },async () => {
  const channels = (await db.query('SELECT * FROM comm_channels')).rows;
  for (const channel of channels) {
    if(channel.provider==='instagram'){
      try{await runInstagramChannel(channel);}catch(error){console.error('[Instagram worker] Canal com falha.',error.code||error.providerCode||'processing');}
      continue;
    }
    if (channel.enabled) {
      await reconcileConnection(channel);
      await runChannelSchedule(channel);
    }
    const incoming = await db.query(`SELECT * FROM comm_messages WHERE channel_id=$1 AND direction='in'
      AND processed_at IS NULL ORDER BY created_at LIMIT 20`,[channel.id]);
    for (const message of incoming.rows) {
      const chat=(await db.query('SELECT remote_jid FROM comm_conversations WHERE id=$1 AND channel_id=$2',[message.conversation_id,channel.id])).rows[0];
      const admin=chat && await registeredAdmin(channel,chat.remote_jid);
      if(!admin && Date.now()-new Date(message.created_at).getTime()<5000)continue;
      if (channel.enabled && channel.app!=='imobgrowth' && channel.state==='open' && message.provider_id && message.source==='whatsapp') {
        if (chat) await evolution.markRead(channel.instance,message.provider_jid||chat.remote_jid,message.provider_id);
      }
      await processIncoming(channel,message);
    }
    const outgoing = await db.query("SELECT * FROM comm_messages WHERE channel_id=$1 AND status='queued' ORDER BY CASE WHEN source='admin' THEN 0 ELSE 1 END,created_at LIMIT 20",[channel.id]);
    for (const message of outgoing.rows) await sendQueued(channel,message);
    await syncDepartureLabels(channel);
    await syncWhatsappProfiles(channel).catch(error=>console.error('[WhatsApp contatos]',error.message));
  }
  await recordWorkerHealth();
});
await boss.unschedule('communications-tick');
const dispatch = async () => {
  if (await boss.getQueueSize('communications-tick',{before:'completed'})) return;
  await boss.send('communications-tick',{}, { singletonKey:'tick',retryLimit:3,retryDelay:30,retryBackoff:true });
};
await dispatch();
const timer = setInterval(() => {
  dispatch()
    .catch(err => console.error('[Comunicação dispatch]',err.message));
},1000);
const shutdown = async () => { clearInterval(timer); await boss.stop(); await Promise.all([db.end(),communicationsLocks.end(),fitflowPool.end()]); process.exit(0); };
process.on('SIGTERM',shutdown);
process.on('SIGINT',shutdown);
