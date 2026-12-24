import { communicationsPool as db } from './database.js';
import { pauseConversation, audit } from './repository.js';

// Pilot limits are product safeguards, not WhatsApp-approved quotas.
export const sendingDecision = ({ inboundAt, lastSentAt, daily, hourly, failures }, now) => {
  if (!inboundAt || now-new Date(inboundAt)>24*60*60*1000 || new Date(inboundAt)>now) return 'expired';
  if (failures >= 3) return 'suspend';
  if (daily >= 100 || hourly >= 12 || (lastSentAt && now-new Date(lastSentAt)<10000)) return 'wait';
  return 'send';
};
export const allowQueuedSend = async (channel, chat, message, now) => {
  const { rows } = await db.query(`SELECT
    (SELECT max(created_at) FROM comm_messages WHERE conversation_id=$2 AND direction='in'
      AND source IN ('whatsapp','whatsapp_disabled') AND created_at<=$3) AS "inboundAt",
    max(coalesce(processed_at,created_at)) FILTER (WHERE status IN ('sent','delivered','read','sending','uncertain')) AS "lastSentAt",
    count(*) FILTER (WHERE status IN ('sent','delivered','read','sending','uncertain')
      AND (coalesce(processed_at,created_at) AT TIME ZONE $4)::date=($3::timestamptz AT TIME ZONE $4)::date)::int AS daily,
    count(*) FILTER (WHERE conversation_id=$2 AND status IN ('sent','delivered','read','sending','uncertain')
      AND coalesce(processed_at,created_at)>$3::timestamptz-interval '1 hour')::int AS hourly,
    count(*) FILTER (WHERE status='uncertain' AND coalesce(processed_at,created_at)>$3::timestamptz-interval '15 minutes')::int AS failures
    FROM comm_messages WHERE channel_id=$1 AND direction='out'`,[channel.id,chat.id,now,channel.timezone]);
  // Scheduled billing and registered-admin receipt alerts can start a conversation.
  // lead_greeting: primeira mensagem do ImobGrowth a quem deixou o telefone no site ou portal (opt-in e teto diário em imobgrowth/ai.js).
  const counters=message.adminImmediate && ['admin','rules','manual'].includes(message.source)?{...rows[0],lastSentAt:null,hourly:0}:rows[0];
  const decision = sendingDecision(['admin_receipt','admin_notice','billing','payment_review_notice','promise_followup','lead_greeting'].includes(message.source) ? {...counters,inboundAt:now} : counters,now);
  if (decision === 'expired') {
    await db.query("UPDATE comm_messages SET status='cancelled',processed_at=now() WHERE id=$1 AND status='queued'",[message.id]);
    await pauseConversation(chat.id,'Sem mensagem recente do contato: envio bloqueado');
  }
  if (decision === 'suspend') {
    await db.query('UPDATE comm_channels SET enabled=false,updated_at=now() WHERE id=$1',[channel.id]);
    await audit(channel,'worker','sending_suspended',{reason:'Três envios incertos em 15 minutos'});
  }
  return decision === 'send';
};
