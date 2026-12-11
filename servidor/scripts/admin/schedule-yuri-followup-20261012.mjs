import {communicationsPool as db} from '../../src/communications/database.js';
import {fitflowPool as fit} from '../../src/db_fitflow.js';
import {rememberMemberName} from '../../src/communications/fitflow-member-name.js';
import {registerPaymentPromise,notifyPromiseAdmin} from '../../src/communications/fitflow-payment-promises.js';

try {
  const channel=(await db.query("SELECT * FROM comm_channels WHERE id=$1 AND organization_id=$2 AND app='fitflow'",['1b16c413-db32-4cd3-9248-fd1cd06d7e6e','133cd55a-1590-4884-9dc6-f442e84d54aa'])).rows[0];
  const member=(await fit.query('SELECT id,name,phone FROM members WHERE id=$1 AND organization_id=$2',['05c5e2ba-80cc-43d8-a7a0-8db7608f2ebd',channel.organization_id])).rows[0];
  const chat=(await db.query('SELECT * FROM comm_conversations WHERE id=$1 AND channel_id=$2',['b7961956-a9db-428d-8f66-abeddc1669b9',channel.id])).rows[0];
  if (member?.name!=='Yuri de Lima Miranda' || member.phone!=='85981497696' || chat.remote_jid!=='5585981497696@s.whatsapp.net') throw new Error('Cadastro ou conversa alterados; revisar.');
  const contact=(await db.query('SELECT opted_out,billing_paused FROM comm_contacts WHERE channel_id=$1 AND remote_jid=$2',[channel.id,chat.remote_jid])).rows[0];
  if (contact?.opted_out || contact?.billing_paused || chat.mode!=='automatic' || chat.departed) throw new Error('Contato pausado; acompanhamento não registrado.');
  await rememberMemberName(chat,member);
  const promise=await registerPaymentPromise(channel,chat,member,'administrator-yuri-20261012',new Date('2026-10-12T17:00:00Z'),'administrator-request');
  if (!promise) throw new Error('Nenhuma mensalidade em aberto para acompanhar.');
  await notifyPromiseAdmin(channel,promise,'📅 *Acompanhamento agendado*\n\nAluno: Yuri de Lima Miranda\nO administrador informou que o aluno pretende pagar hoje. O sistema perguntará se conseguiu pagar em 13/10/2026, às 9h, no horário do CT, se a mensalidade continuar em aberto.\n\nSe as faturas acompanhadas já constarem como pagas, o administrador será avisado e a pergunta será dispensada. Nenhum pagamento foi confirmado apenas pela promessa.','scheduled');
  console.log(JSON.stringify({student:member.name,promiseId:promise.id,dueAt:promise.due_at,status:promise.status,paymentUnchanged:true}));
} finally {await db.end();await fit.end();}
