import { randomUUID } from 'node:crypto';
import { analyzeIndicators, liveAiAvailable } from '../ai/live.js';
import { adminWhatsappRecipients } from './fitflow-admin-whatsapp.js';
import { communicationsPool as db } from './database.js';
import { localClock } from './policies.js';
import { conversation, queueMessage } from './repository.js';

const enabled = channel => channel.app === 'fitflow' && liveAiAvailable(channel);

const claim = async (channel, agent, key, context={}) => {
  const result=await db.query(`INSERT INTO comm_agent_runs(id,channel_id,agent_key,run_key,context)
    VALUES($1,$2,$3,$4,$5) ON CONFLICT(channel_id,agent_key,run_key) DO NOTHING RETURNING id`,[randomUUID(),channel.id,agent,key,context]);
  return result.rows[0]?.id || null;
};

const finish = (id,status,output='') => db.query('UPDATE comm_agent_runs SET status=$2,output=$3,completed_at=now() WHERE id=$1',[id,status,String(output).slice(0,1800)]);

const notifyAdmins = async (channel, body, source, key) => {
  for (const jid of await adminWhatsappRecipients(channel)) {
    await queueMessage(channel,await conversation(channel,jid),body,{source,key:`${key}:${jid}`});
  }
};

export const runEnrollmentAgent = async (channel, now=new Date()) => {
  if (!enabled(channel)) return;
  const leads=await db.query(`SELECT c.id,c.remote_jid,c.business_state,c.service_summary,
    count(m.id) FILTER(WHERE m.direction='out' AND m.source='agent_enrollment')::int AS followups
    FROM comm_conversations c JOIN comm_contacts ct ON ct.channel_id=c.channel_id AND ct.remote_jid=c.remote_jid
    LEFT JOIN comm_messages m ON m.conversation_id=c.id
    WHERE c.channel_id=$1 AND c.mode='automatic' AND c.service_status='new_interest'
      AND c.followup_due_at<=now() AND NOT c.departed AND NOT ct.opted_out
    GROUP BY c.id,c.remote_jid,c.business_state,c.service_summary HAVING count(m.id) FILTER(WHERE m.direction='out' AND m.source='agent_enrollment')<2
    ORDER BY c.followup_due_at LIMIT 10`,[channel.id]);
  for (const lead of leads.rows) {
    const day=localClock(channel.timezone,now).day;
    const run=await claim(channel,'enrollment_followup',`${lead.id}:${day}`,{conversationId:lead.id,followups:lead.followups});
    if (!run) continue;
    try {
      const chat=await conversation(channel,lead.remote_jid);
      await queueMessage(channel,chat,'Oi! 😊 Passando para saber se você ainda quer continuar seu interesse em treinar. Se quiser, escreva QUERO TREINAR e eu sigo com você. Se preferir, escreva MENU para ver horários e planos.',{source:'agent_enrollment',key:`agent-enrollment:${lead.id}:${day}`});
      await db.query("UPDATE comm_conversations SET followup_due_at=now()+interval '24 hours',updated_at=now() WHERE id=$1",[lead.id]);
      await finish(run,'completed','Retorno de matrícula colocado na fila.');
    } catch (error) { await finish(run,'failed',error.message); }
  }
};

const operationalSnapshot = async channel => {
  const [conversations,reviews,promises]=await Promise.all([
    db.query(`SELECT count(*) FILTER(WHERE service_status='new_interest')::int AS interests,
      count(*) FILTER(WHERE service_status<>'resolved' AND followup_due_at<now())::int AS overdue,
      count(*) FILTER(WHERE pending_reason IS NOT NULL)::int AS pending
      FROM comm_conversations WHERE channel_id=$1 AND merged_into IS NULL`,[channel.id]),
    db.query("SELECT count(*)::int AS count FROM comm_payment_reviews WHERE channel_id=$1 AND status='pending'",[channel.id]),
    db.query("SELECT count(*)::int AS count FROM comm_payment_promises WHERE channel_id=$1 AND status IN ('waiting','queued','asked','answered')",[channel.id]),
  ]);
  return {...conversations.rows[0],paymentReviews:reviews.rows[0].count,paymentPromises:promises.rows[0].count};
};

export const runAdministrativeAgent = async (channel, now=new Date()) => {
  if (!enabled(channel) || localClock(channel.timezone,now).hour<8) return;
  const day=localClock(channel.timezone,now).day;
  const snapshot=await operationalSnapshot(channel);
  const run=await claim(channel,'administrative_routine',day,snapshot);
  if (!run) return;
  try {
    const text=`📌 Rotina administrativa — ${day.split('-').reverse().join('/')}\n\n• ${snapshot.interests} interesse(s) em acompanhamento\n• ${snapshot.overdue} retorno(s) fora do prazo\n• ${snapshot.pending} conversa(s) com pendência\n• ${snapshot.paymentReviews} pagamento(s) para conferir\n• ${snapshot.paymentPromises} promessa(s) de pagamento acompanhada(s)\n\nUse ADMIN no WhatsApp para consultar os detalhes.`;
    await notifyAdmins(channel,text,'admin_notice',`agent-admin:${day}`);
    await finish(run,'completed',text);
  } catch (error) { await finish(run,'failed',error.message); }
};

export const runIndicatorsAgent = async (channel, day, digest) => {
  if (!enabled(channel)) return;
  const report=digest?.report || {};
  const snapshot=await operationalSnapshot(channel);
  const context={date:day,reminders:Number(digest?.reminders||0),received:Number(digest?.received||0),paidToday:Number(digest?.payments||0),interests:Number(snapshot.interests||0),overdue:Number(snapshot.overdue||0),paymentReviews:Number(snapshot.paymentReviews||0),unanswered:report.unanswered?.length||0,deliveryIssues:report.deliveryIssues?.length||0,clarifications:report.unrecognized?.length||0};
  const run=await claim(channel,'indicators_analysis',day,context);
  if (!run) return;
  try {
    const analysis=await analyzeIndicators(channel,`Indicadores do CT em ${day}: ${JSON.stringify(context)}`);
    const text=analysis ? `📊 Análise de indicadores — ${day.split('-').reverse().join('/')}\n\n${analysis}` : '📊 Análise de indicadores indisponível hoje. Os dados continuam disponíveis no relatório diário.';
    await notifyAdmins(channel,text,'agent_indicators',`agent-indicators:${day}`);
    await finish(run,analysis?'completed':'skipped',text);
  } catch (error) { await finish(run,'failed',error.message); }
};
