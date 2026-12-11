import {mkdir,writeFile} from 'node:fs/promises';
import {fitflowPool as fit} from '../../src/db_fitflow.js';
import {communicationsPool as db} from '../../src/communications/database.js';
import {syncMemberPaymentStatus} from '../../src/fitflow_billing_helpers.js';
import {notifyDepartureSummary} from '../../src/communications/fitflow-departure-summary.js';

const org='133cd55a-1590-4884-9dc6-f442e84d54aa',memberId='9ed92256-cf03-4cd9-81c2-404b70a27596';
const july='cb72ce5f-4c06-4282-96ff-e17927eb8d26',august='ed07fba7-776f-4d54-8456-cc9c583042bc';
const referenceId='bfb52586-28c6-4d09-9988-73bddc24fbc9';
try {
  const member=(await fit.query('SELECT id,name FROM members WHERE id=$1 AND organization_id=$2',[memberId,org])).rows[0];
  const channel=(await db.query('SELECT * FROM comm_channels WHERE organization_id=$1 AND app=$2',[org,'fitflow'])).rows[0];
  const chat=(await db.query('SELECT * FROM comm_conversations WHERE channel_id=$1 AND id=$2',[channel.id,'f09839b9-9705-41d5-a6d0-b333378d5b5d'])).rows[0];
  if (!member || !chat) throw new Error('Cadastro ou conversa ausente.');
  const client=await fit.connect();
  try {
    await client.query('BEGIN');
    const invoices=(await client.query('SELECT * FROM payments WHERE organization_id=$1 AND member_id=$2 AND id=ANY($3::uuid[]) FOR UPDATE',[org,memberId,[july,august]])).rows;
    if (invoices.length!==2 || !invoices.every(p=>['pending','late'].includes(p.status) && p.type==='monthly' && p.reference_month===(p.id===july?'2026-07':'2026-08'))) throw new Error('Faturas alteradas; revisar antes de executar.');
    const token=(await client.query('SELECT mercadopago_access_token FROM organizations WHERE id=$1',[org])).rows[0].mercadopago_access_token;
    for(const invoice of invoices) {
      if (!invoice.mercadopago_payment_id) continue;
      const response=await fetch('https://api.mercadopago.com/v1/payments/'+invoice.mercadopago_payment_id,{headers:{Authorization:'Bearer '+token},signal:AbortSignal.timeout(15000)});
      const payment=await response.json();
      if (!response.ok || payment.status!=='cancelled') throw new Error('Pix não expirado/cancelado; interrompida alteração financeira.');
    }
    await mkdir('logs/mcp-backups',{recursive:true});
    await writeFile(`logs/mcp-backups/pablo-invoices-${Date.now()}.json`,JSON.stringify({member,invoices,chat}),{mode:0o600});
    await client.query("UPDATE payments SET status='cancelled',cancel_reason='Não vai treinar mais',notes=concat_ws(E'\n',nullif(notes,''),'Não vai treinar mais — cancelado por solicitação do administrador em 12/10/2026.'),updated_at=now() WHERE id=$1 AND organization_id=$2 AND member_id=$3",[july,org,memberId]);
    await client.query('DELETE FROM payments WHERE id=$1 AND organization_id=$2 AND member_id=$3',[august,org,memberId]);
    await client.query('COMMIT');
  } catch(error) {await client.query('ROLLBACK');throw error;}
  finally {client.release();}
  await syncMemberPaymentStatus(memberId);
  const jids=[chat.remote_jid,'5588982284021@s.whatsapp.net'];
  await db.query('UPDATE comm_contacts SET billing_paused=true WHERE channel_id=$1 AND remote_jid=ANY($2::text[])',[channel.id,jids]);
  await db.query("UPDATE comm_messages SET status='cancelled',processed_at=now() WHERE channel_id=$1 AND payment_id=ANY($2::uuid[]) AND status='queued'",[channel.id,[july,august]]);
  await db.query("UPDATE comm_conversations SET departed=true,followup_due_at=NULL,business_state='{}',service_status='resolved',service_summary=$3,app_identity=$4 WHERE channel_id=$1 AND remote_jid=ANY($2::text[])",[channel.id,jids,'Aluno não vai treinar mais, por informação do administrador. Agosto excluído; julho cancelado. Contato pediu PARAR; despedida e feedback não enviados.',{method:'full_name',memberId,name:member.name}]);
  await db.query('INSERT INTO comm_audit(channel_id,actor,action,details) VALUES($1,$2,$3,$4)',[channel.id,'administrator-request','departure_invoices_adjusted',{memberId,deleted:august,cancelled:july,reason:'Não vai treinar mais',studentMessageSent:false}]);
  await notifyDepartureSummary(channel,chat,{memberId,memberName:member.name,reason:'Não informado pelo aluno; saída registrada por solicitação do administrador.',financialSummary:'Agosto/2026 excluído; julho/2026 cancelado com a observação Não vai treinar mais.'},{id:referenceId},'Não solicitado: o aluno enviou PARAR. Nenhuma nova mensagem foi enviada ao aluno.');
  console.log(JSON.stringify({deleted:'2026-08',cancelled:'2026-07',studentMessageSent:false,adminSummaryQueued:true}));
} finally {await fit.end();await db.end();}
