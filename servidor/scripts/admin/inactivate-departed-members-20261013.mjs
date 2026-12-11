import {communicationsPool as db} from '../../src/communications/database.js';
import {fitflowPool as fit} from '../../src/db_fitflow.js';
import {audit} from '../../src/communications/repository.js';
import {cancelTrainingMembership} from '../../src/communications/fitflow-membership-cancellation.js';

const channelId='1b16c413-db32-4cd3-9248-fd1cd06d7e6e';
const expected=[
  ['c4ca2fcb-60d2-404c-b86c-1a7316bc1b93','Carlos Daniel Mariano dos santos'],
  ['9ed92256-cf03-4cd9-81c2-404b70a27596','PABLO BERNARDO MAGALHÃES SOUSA'],
  ['3cb82d4e-5825-4ced-98b3-6e2daf863461','SOFIA TEIXEIRA'],
  ['54b99a90-5cd1-4675-92b0-cbc9737dca17','José Renato Matias de Araújo'],
];
try {
  const channel=(await db.query('SELECT * FROM comm_channels WHERE id=$1',[channelId])).rows[0];
  if(channel?.organization_id!=='133cd55a-1590-4884-9dc6-f442e84d54aa')throw new Error('CT incorreto.');
  const members=(await fit.query('SELECT id,name,status,payment_status,final_amount,notes,phone,whatsapp FROM members WHERE organization_id=$1 AND id=ANY($2::uuid[])',[channel.organization_id,expected.map(([id])=>id)])).rows;
  if(members.length!==expected.length || expected.some(([id,name])=>!members.some(m=>m.id===id && m.name===name)))throw new Error('Cadastros divergentes; nada alterado.');
  const ledger=async()=>JSON.stringify((await fit.query('SELECT id,status,expected_amount,paid_amount,paid_at FROM payments WHERE organization_id=$1 AND member_id=ANY($2::uuid[]) ORDER BY id',[channel.organization_id,expected.map(([id])=>id)])).rows);
  const before=await ledger();
  await audit(channel,'administrator-request','departure_membership_backfill_snapshot',{members});
  for(const member of members) {
    await cancelTrainingMembership(channel,member,'administrator-request');
    let phone=String(member.whatsapp||member.phone||'').replace(/\D/g,'');if(/^\d{10,11}$/.test(phone))phone=`55${phone}`;
    const match=/^55(\d{2})(9?\d{8})$/.exec(phone);
    const digits=match?.[2].length===9?match[2].slice(1):match?.[2];
    const aliases=match?[`55${match[1]}${digits}@s.whatsapp.net`,`55${match[1]}9${digits}@s.whatsapp.net`]:[`${phone}@s.whatsapp.net`];
    await db.query('UPDATE comm_contacts SET billing_paused=true WHERE channel_id=$1 AND remote_jid=ANY($2::text[])',[channelId,aliases]);
    await db.query('UPDATE comm_conversations SET departed=true,followup_due_at=NULL WHERE channel_id=$1 AND remote_jid=ANY($2::text[])',[channelId,aliases]);
    await db.query("UPDATE comm_messages SET status='cancelled',processed_at=now() WHERE channel_id=$1 AND source='billing' AND status='queued' AND conversation_id IN (SELECT id FROM comm_conversations WHERE channel_id=$1 AND remote_jid=ANY($2::text[]))",[channelId,aliases]);
  }
  if(before!==await ledger())throw new Error('Financeiro mudou durante a operação; conferir antes de repetir.');
  console.log(JSON.stringify({updated:(await fit.query('SELECT name,status,payment_status FROM members WHERE organization_id=$1 AND id=ANY($2::uuid[])',[channel.organization_id,expected.map(([id])=>id)])).rows,invoicesPreserved:true,messagesSent:0}));
} finally {await db.end();await fit.end();}
