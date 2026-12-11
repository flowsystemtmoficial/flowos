import { communicationsPool as db } from './database.js';
import { getBusinessAdapter } from './adapters.js';
import { localClock, normalizePhone } from './policies.js';
import { conversation, queueMessage,withConversationLock } from './repository.js';
import { runAdministrativeAgent, runEnrollmentAgent, runIndicatorsAgent } from './fga-connect-agents.js';

export const runChannelSchedule = async (channel, now = new Date()) => {
  if (channel.app !== 'fitflow') return;
  const { day,hour } = localClock(channel.timezone,now);
  const adapter = getBusinessAdapter(channel.app);
  await runEnrollmentAgent(channel,now);
  await runAdministrativeAgent(channel,now);
  await adapter.runPaymentPromises?.(channel,now);
  if (hour === 9 && channel.billing_enabled) {
    const completed = await db.query("SELECT 1 FROM comm_scheduler_runs WHERE channel_id=$1 AND day=$2 AND kind='billing'",[channel.id,day]);
    if (completed.rowCount) return;
    const candidates = await adapter.billingCandidates(channel,day);
    for (const candidate of candidates) {
      if ((await db.query("SELECT 1 FROM comm_payment_promises WHERE channel_id=$1 AND $2::uuid=ANY(payment_ids) AND (status IN ('waiting','queued') OR status IN ('asked','answered') AND (due_at AT TIME ZONE $3)::date=$4::date) LIMIT 1",[channel.id,candidate.id,channel.timezone,day])).rowCount) continue;
      if ((await db.query("SELECT 1 FROM comm_payment_reviews WHERE channel_id=$1 AND status='pending' AND $2::uuid=ANY(payment_ids) LIMIT 1",[channel.id,candidate.id])).rowCount) continue;
      const phone = normalizePhone(candidate.whatsapp || candidate.phone);
      if (!phone) continue;
      const jid = `${phone}@s.whatsapp.net`;
      await db.query(`INSERT INTO comm_contacts(channel_id,remote_jid,member_id) VALUES($1,$2,$3)
        ON CONFLICT(channel_id,remote_jid) DO UPDATE SET member_id=EXCLUDED.member_id`,[channel.id,jid,candidate.member_id]);
      const contact = (await db.query('SELECT opted_out,billing_paused FROM comm_contacts WHERE channel_id=$1 AND remote_jid=$2',[channel.id,jid])).rows[0];
      if (contact?.opted_out || contact?.billing_paused) continue;
      const chat = await conversation(channel,jid);
      if (chat.mode === 'human') continue;
      await queueMessage(channel,chat,'Lembrete de mensalidade',{ source:'billing',paymentId:candidate.id,
        stage:String(candidate.days_until),key:`billing:${candidate.id}:${Number(candidate.days_until)===0 ? 'due' : `overdue:${-Number(candidate.days_until)}`}` });
    }
    await db.query("INSERT INTO comm_scheduler_runs(channel_id,day,kind) VALUES($1,$2,'billing') ON CONFLICT DO NOTHING",[channel.id,day]);
  }
  if (hour < 18) return;
  return withConversationLock(`digest:${channel.id}:${day}`,async()=>{
  const completed = await db.query('SELECT 1 FROM comm_digests WHERE channel_id=$1 AND day=$2 AND notified_at IS NOT NULL',[channel.id,day]);
  if (completed.rowCount) return;
  const { rows } = await db.query(`SELECT
    count(*) FILTER(WHERE source='billing' AND status IN ('sent','delivered','read'))::int AS reminders,
    count(*) FILTER(WHERE status='uncertain')::int AS uncertain,
    count(*) FILTER(WHERE direction='in' AND source IN ('whatsapp','whatsapp_disabled'))::int AS received
    FROM comm_messages WHERE channel_id=$1 AND (CASE WHEN direction='out' THEN coalesce(processed_at,created_at) ELSE created_at END AT TIME ZONE $3)::date=$2::date`,[channel.id,day,channel.timezone]);
  const pending = await db.query('SELECT count(*)::int AS count FROM comm_conversations WHERE channel_id=$1 AND merged_into IS NULL AND pending_reason IS NOT NULL',[channel.id]);
  const service=await db.query(`SELECT count(*) FILTER(WHERE service_status='new_interest')::int AS interests,
    count(*) FILTER(WHERE service_status<>'resolved' AND followup_due_at<now())::int AS overdue FROM comm_conversations WHERE channel_id=$1 AND merged_into IS NULL`,[channel.id]);
  const summary = { ...rows[0],...service.rows[0],pending:pending.rows[0].count,payments:await adapter.paidToday(channel,day),
    ...(adapter.dailyReport?{report:await adapter.dailyReport(channel,day)}:{}) };
  await db.query(`INSERT INTO comm_digests(channel_id,day,summary) VALUES($1,$2,$3)
    ON CONFLICT(channel_id,day) DO NOTHING`,[channel.id,day,summary]);
  const stored=(await db.query('SELECT summary,notified_at FROM comm_digests WHERE channel_id=$1 AND day=$2',[channel.id,day])).rows[0];
  if (!stored.notified_at) {
    await adapter.notify(channel,day,stored.summary);
    await db.query('UPDATE comm_digests SET notified_at=now() WHERE channel_id=$1 AND day=$2',[channel.id,day]);
  }
  await runIndicatorsAgent(channel,day,stored.summary);
  });
};
