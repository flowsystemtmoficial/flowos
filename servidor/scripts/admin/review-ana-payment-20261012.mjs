import {fitflowPool as fit} from '../../src/db_fitflow.js';
import {communicationsPool as db} from '../../src/communications/database.js';
import {rememberMemberName} from '../../src/communications/fitflow-member-name.js';
import {openPaymentReview} from '../../src/communications/fitflow-payment-review.js';
import {audit,withConversationLock} from '../../src/communications/repository.js';
import {communicationsLocks} from '../../src/communications/database.js';

try {
  const channel=(await db.query("SELECT * FROM comm_channels WHERE app='fitflow' AND organization_id=$1",['133cd55a-1590-4884-9dc6-f442e84d54aa'])).rows[0];
  await withConversationLock('47e077f0-18e6-4b5d-91c6-eb84341cd086',async()=>{
    const chat=(await db.query('SELECT * FROM comm_conversations WHERE id=$1 AND channel_id=$2',['47e077f0-18e6-4b5d-91c6-eb84341cd086',channel.id])).rows[0];
    const member=(await fit.query('SELECT id,name,phone FROM members WHERE id=$1 AND organization_id=$2',['18da0910-82a3-48d7-91e0-929d7350fbe6',channel.organization_id])).rows[0];
    const message=(await db.query('SELECT * FROM comm_messages WHERE id=$1 AND channel_id=$2 AND conversation_id=$3',['675928da-d1aa-4a99-826f-3df5d7af297e',channel.id,chat.id])).rows[0];
    if (!member || member.phone!=='8892557661' || message?.body!=='Mas paguei dia 05/10') throw new Error('Cadastro ou mensagem alterados; revisar.');
    await rememberMemberName(chat,member);
    await audit(channel,'administrator-request','payment_review_member_identified',{memberId:member.id,claimMessageId:message.id});
    const review=await openPaymentReview(channel,chat,message,member);
    console.log(JSON.stringify({reviewId:review.id,student:member.name,status:review.status,paymentUnchanged:true}));
  });
} finally {await fit.end();await db.end();await communicationsLocks.end();}
