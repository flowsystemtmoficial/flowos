import { communicationsPool as db } from './database.js';
import { evolution } from './evolution.js';
import { audit } from './repository.js';
const lastCheck = new Map();

export const reconcileConnection = async channel => {
  if (Date.now()-(lastCheck.get(channel.id)||0)<60000) return;
  lastCheck.set(channel.id,Date.now());
  let state='unavailable';
  try {
    const result=await evolution.connectionState(channel.instance);
    state=result.instance?.state || result.state || 'disconnected';
    const webhook=await evolution.webhookState(channel.instance);
    if (!webhook.enabled || webhook.url !== process.env.EVOLUTION_WEBHOOK_URL
      || webhook.headers?.['x-evolution-secret'] !== process.env.EVOLUTION_WEBHOOK_SECRET) {
      await evolution.configureWebhook(channel.instance);
      await audit(channel,'worker','webhook_repaired');
    }
  } catch {state='unavailable';}
  if (state !== channel.state) {
    await db.query('UPDATE comm_channels SET state=$2,updated_at=now() WHERE id=$1',[channel.id,String(state).slice(0,30)]);
    await audit(channel,'worker','connection_changed',{state});
  }
};
