import { randomUUID } from 'node:crypto';
import { replyChoices } from './choices.js';
import { communicationsPool as db, communicationsLocks, requireCommunications } from './database.js';
import {resolveConversation} from './conversation-addresses.js';

export const getChannel = async scope => {
  requireCommunications();
  const { rows } = await db.query('SELECT * FROM comm_channels WHERE app=$1 AND organization_id=$2 AND provider=$3', [scope.app,scope.organizationId,scope.provider||'whatsapp']);
  return rows[0] || null;
};
export const ensureChannel = async scope => {
  requireCommunications();
  const provider=scope.provider||'whatsapp';
  if(!['whatsapp','instagram'].includes(provider))throw new Error('Canal inválido.');
  await db.query(`INSERT INTO comm_channels(id,app,organization_id,instance,provider) VALUES($1,$2,$3,$4,$5)
    ON CONFLICT(app,organization_id,provider) DO NOTHING`, [randomUUID(),scope.app,scope.organizationId,`${provider==='instagram'?'ig':'fga'}-${scope.app}-${scope.organizationId}`,provider]);
  return getChannel(scope);
};
export const audit = (channel, actor, action, details = {}) => db.query(
  'INSERT INTO comm_audit(channel_id,actor,action,details) VALUES($1,$2,$3,$4)', [channel.id,actor,action,details]);
export const conversation = resolveConversation;
export const scopedConversation = async (channel, id) => {
  const { rows } = await db.query('SELECT * FROM comm_conversations WHERE channel_id=$1 AND id=$2',[channel.id,id]);
  if (!rows[0]) throw Object.assign(new Error('Conversa não encontrada.'), { statusCode: 404 });
  if(rows[0].merged_into)return scopedConversation(channel,rows[0].merged_into);
  return rows[0];
};
export const pauseConversation = (id, reason) => db.query(
  "UPDATE comm_conversations SET mode='human',pending_reason=$2,service_status='waiting_team',followup_due_at=coalesce(followup_due_at,now()+interval '4 hours'),updated_at=now() WHERE id=$1", [id,reason]);
export const queueMessage = async (channel, chat, body, metadata = {}) => {
  const source=metadata.source || 'rules';
  const choices=!metadata.mediaId && ['rules','admin','billing'].includes(source) ? replyChoices(body) : [];
  const interactive=metadata.interactive || (choices.length ? {choices,page:0} : null);
  const { rows } = await db.query(`INSERT INTO comm_messages(id,channel_id,conversation_id,direction,body,status,source,dedupe_key,payment_id,stage,media_id,kind,interactive)
    VALUES($1,$2,$3,'out',$4,'queued',$5,$6,$7,$8,$9,$10,$11) ON CONFLICT DO NOTHING RETURNING *`,
  [randomUUID(),channel.id,chat.id,body,source,metadata.key || null,metadata.paymentId || null,metadata.stage || null,metadata.mediaId || null,metadata.mediaId ? 'attachment' : 'text',interactive]);
  return rows[0];
};
export const withConversationLock = async (id, callback) => {
  if(/^[0-9a-f-]{36}$/.test(id))id=(await db.query('SELECT coalesce(merged_into,id) AS id FROM comm_conversations WHERE id=$1',[id])).rows[0]?.id||id;
  const client = await communicationsLocks.connect();
  try {
    await client.query('SELECT pg_advisory_lock(hashtextextended($1,0))',[id]);
    return await callback(client);
  } finally {
    await client.query('SELECT pg_advisory_unlock(hashtextextended($1,0))',[id]).catch(() => {});
    client.release();
  }
};
export const withConversationTransaction = (id,callback) => withConversationLock(id,async client => {
  await client.query('BEGIN');
  try { const result = await callback(client); await client.query('COMMIT'); return result; }
  catch (err) { await client.query('ROLLBACK'); throw err; }
});
