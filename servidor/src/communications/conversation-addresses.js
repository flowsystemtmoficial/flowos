import {randomUUID} from 'node:crypto';
import {communicationsPool as db} from './database.js';
import {whatsappAddresses,whatsappAddressKey} from './whatsapp-addresses.js';

export async function resolveConversation(channel,jid) {
  const client=await db.connect(),aliases=whatsappAddresses(jid);
  try {
    await client.query('BEGIN');
    await client.query('SELECT pg_advisory_xact_lock(hashtextextended($1,0))',[`address:${channel.id}:${whatsappAddressKey(jid)}`]);
    const rows=(await client.query('SELECT * FROM comm_conversations WHERE channel_id=$1 AND remote_jid=ANY($2::text[]) AND merged_into IS NULL ORDER BY updated_at DESC',[channel.id,aliases])).rows;
    let chat=rows.find(c=>c.remote_jid===jid)||rows[0];
    const defaultMode=['triforce','imobgrowth'].includes(channel.app)?'human':'automatic';
    if(!chat)chat=(await client.query('INSERT INTO comm_conversations(id,channel_id,remote_jid,mode) VALUES($1,$2,$3,$4) RETURNING *',[randomUUID(),channel.id,jid,defaultMode])).rows[0];
    await client.query('UPDATE comm_conversations SET updated_at=now() WHERE id=$1',[chat.id]);
    for(const address of new Set([jid,chat.remote_jid]))await client.query('INSERT INTO comm_contacts(channel_id,remote_jid) VALUES($1,$2) ON CONFLICT DO NOTHING',[channel.id,address]);
    await client.query(`UPDATE comm_contacts SET opted_out=(SELECT bool_or(opted_out) FROM comm_contacts WHERE channel_id=$1 AND remote_jid=ANY($2::text[])),
      billing_paused=(SELECT bool_or(billing_paused) FROM comm_contacts WHERE channel_id=$1 AND remote_jid=ANY($2::text[]))
      WHERE channel_id=$1 AND remote_jid=ANY($2::text[])`,[channel.id,aliases]);
    await client.query('COMMIT');return chat;
  } catch(error){await client.query('ROLLBACK');throw error;}
  finally{client.release();}
}

export async function mergeConversationAddresses(channel) {
  const rows=(await db.query('SELECT c.*,ct.member_id FROM comm_conversations c LEFT JOIN comm_contacts ct ON ct.channel_id=c.channel_id AND ct.remote_jid=c.remote_jid WHERE c.channel_id=$1 AND c.merged_into IS NULL',[channel.id])).rows;
  const groups=new Map();for(const c of rows){const key=whatsappAddressKey(c.remote_jid);groups.set(key,[...(groups.get(key)||[]),c]);}
  let merged=0,conflicts=0;
  for(const [key,group] of groups) {
    if(group.length<2)continue;
    const identities=new Set(group.flatMap(c=>[c.app_identity?.memberId,c.business_state?.memberId,c.member_id]).filter(Boolean));
    if(identities.size>1){conflicts++;await db.query("INSERT INTO comm_audit(channel_id,actor,action,details) VALUES($1,'system','conversation_alias_conflict',$2)",[channel.id,{conversationIds:group.map(c=>c.id)}]);continue;}
    const client=await db.connect();
    try {
      await client.query('BEGIN');await client.query('SELECT pg_advisory_xact_lock(hashtextextended($1,0))',[`address:${channel.id}:${key}`]);
      const current=(await client.query('SELECT * FROM comm_conversations WHERE channel_id=$1 AND id=ANY($2::uuid[]) AND merged_into IS NULL ORDER BY updated_at DESC FOR UPDATE',[channel.id,group.map(c=>c.id)])).rows;
      if(current.length<2){await client.query('COMMIT');continue;}
      const root=current.find(c=>c.app_identity?.method==='full_name')||current.find(c=>c.business_state?.kind)||current[0];
      const state=current.find(c=>c.business_state?.kind && c.business_state.step!=='done')||root;
      const human=current.find(c=>c.mode==='human'),identity=current.find(c=>c.app_identity?.method==='full_name');
      await client.query(`UPDATE comm_conversations SET business_state=$2,app_identity=$3,mode=$4,pending_reason=$5,departed=$6,
        service_status=$7,service_summary=$8,followup_due_at=$9,assigned_to=$10,updated_at=now() WHERE id=$1`,[root.id,state.business_state,identity?.app_identity||root.app_identity,human?'human':root.mode,human?.pending_reason||state.pending_reason,current.some(c=>c.departed),human?.service_status||state.service_status,state.service_summary,human?.followup_due_at||state.followup_due_at,human?.assigned_to||state.assigned_to||root.assigned_to]);
      for(const old of current.filter(c=>c.id!==root.id)) {
        for(const table of ['comm_messages','comm_payment_reviews','comm_payment_promises','comm_payment_receipts','comm_admin_member_operations'])await client.query(`UPDATE ${table} SET conversation_id=$1 WHERE conversation_id=$2 AND channel_id=$3`,[root.id,old.id,channel.id]);
        await client.query(`INSERT INTO comm_label_jobs(conversation_id,channel_id,desired) SELECT $1,channel_id,desired FROM comm_label_jobs WHERE conversation_id=$2
          ON CONFLICT(conversation_id) DO UPDATE SET desired=comm_label_jobs.desired OR EXCLUDED.desired,status='pending'`,[root.id,old.id]);
        await client.query('DELETE FROM comm_label_jobs WHERE conversation_id=$1',[old.id]);
        await client.query('UPDATE comm_conversations SET merged_into=$1 WHERE id=$2 AND channel_id=$3',[root.id,old.id,channel.id]);merged++;
      }
      const addresses=current.map(c=>c.remote_jid);
      await client.query(`UPDATE comm_contacts SET opted_out=(SELECT bool_or(opted_out) FROM comm_contacts WHERE channel_id=$1 AND remote_jid=ANY($2::text[])),
        billing_paused=(SELECT bool_or(billing_paused) FROM comm_contacts WHERE channel_id=$1 AND remote_jid=ANY($2::text[])) WHERE channel_id=$1 AND remote_jid=ANY($2::text[])`,[channel.id,addresses]);
      await client.query("INSERT INTO comm_audit(channel_id,actor,action,details) VALUES($1,'system','conversations_unified',$2)",[channel.id,{rootId:root.id,before:current}]);
      await client.query('COMMIT');
    } catch(error){await client.query('ROLLBACK');throw error;}finally{client.release();}
  }
  return {merged,conflicts};
}
