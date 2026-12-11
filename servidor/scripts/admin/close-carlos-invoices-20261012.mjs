import {mkdir,writeFile} from 'node:fs/promises';
import {fitflowPool as fit} from '../../src/db_fitflow.js';
import {communicationsPool as db} from '../../src/communications/database.js';
import {syncMemberPaymentStatus} from '../../src/fitflow_billing_helpers.js';
import {queueMessage} from '../../src/communications/repository.js';

const org='133cd55a-1590-4884-9dc6-f442e84d54aa',memberId='c4ca2fcb-60d2-404c-b86c-1a7316bc1b93';
const july='ac10b366-ab48-46eb-ab85-f9da7e0c8d24',august='58c99fef-f2bc-4f2c-b0b8-28f338f47e22';
try {
  const member=(await fit.query('SELECT id,name FROM members WHERE id=$1 AND organization_id=$2',[memberId,org])).rows[0];
  const channel=(await db.query('SELECT * FROM comm_channels WHERE organization_id=$1 AND app=$2',[org,'fitflow'])).rows[0];
  const chat=(await db.query('SELECT * FROM comm_conversations WHERE id=$1 AND channel_id=$2',['9367bba3-aeac-4c9f-acdd-1da068e5a5d0',channel.id])).rows[0];
  if (!member || !chat) throw new Error('Cadastro ou conversa ausente.');
  const client=await fit.connect();
  try {
    await client.query('BEGIN');
    const invoices=(await client.query('SELECT * FROM payments WHERE organization_id=$1 AND member_id=$2 AND id=ANY($3::uuid[]) FOR UPDATE',[org,memberId,[july,august]])).rows;
    if (invoices.length!==2 || !invoices.every(p=>['pending','late'].includes(p.status) && p.type==='monthly' && p.reference_month===(p.id===july?'2026-07':'2026-08'))) throw new Error('Faturas alteradas; revisar antes de executar.');
    const token=(await client.query('SELECT mercadopago_access_token FROM organizations WHERE id=$1',[org])).rows[0].mercadopago_access_token;
    for (const invoice of invoices) {
      if (!invoice.mercadopago_payment_id) continue;
      const response=await fetch('https://api.mercadopago.com/v1/payments/'+invoice.mercadopago_payment_id,{headers:{Authorization:'Bearer '+token},signal:AbortSignal.timeout(15000)});
      const payment=await response.json();
      if (!response.ok || payment.status!=='cancelled') throw new Error('Pix não expirado/cancelado; interrompida alteração financeira.');
    }
    await mkdir('logs/mcp-backups',{recursive:true});
    await writeFile(`logs/mcp-backups/carlos-invoices-${Date.now()}.json`,JSON.stringify({member,invoices,chat}),{mode:0o600});
    await client.query("UPDATE payments SET status='cancelled',cancel_reason='Não vai treinar mais',notes=concat_ws(E'\n',nullif(notes,''),'Não vai treinar mais — cancelado por solicitação do administrador em 12/10/2026.'),updated_at=now() WHERE id=$1 AND organization_id=$2 AND member_id=$3",[july,org,memberId]);
    await client.query('DELETE FROM payments WHERE id=$1 AND organization_id=$2 AND member_id=$3',[august,org,memberId]);
    await client.query('COMMIT');
  } catch(error) {await client.query('ROLLBACK');throw error;}
  finally {client.release();}
  await syncMemberPaymentStatus(memberId);
  await db.query('UPDATE comm_contacts SET billing_paused=true WHERE channel_id=$1 AND remote_jid=ANY($2::text[])',[channel.id,[chat.remote_jid,'5588996857063@s.whatsapp.net']]);
  await db.query("UPDATE comm_messages SET status='cancelled',processed_at=now() WHERE channel_id=$1 AND payment_id=ANY($2::uuid[]) AND status='queued'",[channel.id,[july,august]]);
  await db.query('UPDATE comm_conversations SET business_state=$2,app_identity=$3,service_status=$4,mode=$5,pending_reason=NULL WHERE id=$1',[chat.id,{kind:'departure_reason',memberId,memberName:member.name},{method:'full_name',memberId,name:member.name},'open','automatic']);
  await db.query('INSERT INTO comm_audit(channel_id,actor,action,details) VALUES($1,$2,$3,$4)',[channel.id,'administrator-request','departure_invoices_adjusted',{memberId,deleted:august,cancelled:july,reason:'Não vai treinar mais'}]);
  const message=await queueMessage(channel,chat,'Carlos, obrigada por avisar a gente. 😊\n\nO administrador já ajustou suas mensalidades: a fatura de agosto/2026 foi excluída e a de julho/2026 foi cancelada com a observação de que você não vai continuar os treinos. Essas duas faturas não serão mais cobradas por aqui.\n\nSe você se sentir à vontade, pode me contar o motivo de não continuar? Queremos entender sua experiência. Se preferir não responder, escreva *pular*.',{key:'departure-carlos-20261012-admin-confirmed'});
  console.log(JSON.stringify({deleted:'2026-08',cancelled:'2026-07',followupQueued:Boolean(message),messageId:message?.id}));
} finally {await fit.end();await db.end();}
