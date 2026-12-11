import {communicationsPool as db} from '../../src/communications/database.js';
import {fitflowPool as fit} from '../../src/db_fitflow.js';
import {registeredAdmin} from '../../src/communications/fitflow-admin-whatsapp.js';
import {reviewButtons} from '../../src/communications/fitflow-review-decisions.js';
import {conversation,queueMessage} from '../../src/communications/repository.js';

try {
  const review=(await db.query("SELECT * FROM comm_payment_reviews WHERE id=$1 AND channel_id=$2 AND status='pending'",['0eb20b5a-37cd-406d-88df-ff9c8e074439','1b16c413-db32-4cd3-9248-fd1cd06d7e6e'])).rows[0];
  if (!review) throw new Error('Conferência pendente não encontrada; nenhuma mensagem enviada.');
  const channel=(await db.query('SELECT * FROM comm_channels WHERE id=$1',[review.channel_id])).rows[0];
  const member=(await fit.query('SELECT name FROM members WHERE id=$1 AND organization_id=$2',[review.member_id,channel.organization_id])).rows[0];
  if (member?.name!=='Ana Beatriz Sousa' || review.payment_ids.length!==1 || review.payment_ids[0]!=='20fcd579-e70b-4399-9342-bc096c184f6c') throw new Error('Dados da conferência alterados; revisar.');
  const body='💳 *Conferência de pagamento — novos botões*\n\n*Aluna:* Ana Beatriz Sousa\n*Mensalidade:* outubro/2026 · R$ 80,00\n*Mensagem da aluna:* Mas paguei dia 05/10\n\nMestre, você conferiu o recebimento?\n\n*Confirmar* registra essa mensalidade como paga no FitFlow e envia à aluna a confirmação, o pedido de desculpas e o agradecimento.\n\n*Não pagou* mantém a mensalidade em aberto e pede o comprovante à aluna. A data informada por ela não é adotada automaticamente como data do pagamento.';
  const admins=(await fit.query("SELECT phone FROM users WHERE organization_id=$1 AND lower(role::text) IN ('admin','fitflow_admin','owner','dono')",[channel.organization_id])).rows;
  let queued=0;
  for(const row of admins) {
    let number=String(row.phone||'').replace(/\D/g,'');
    if (/^\d{10,11}$/.test(number)) number=`55${number}`;
    const jid=`${number}@s.whatsapp.net`;
    if (!await registeredAdmin(channel,jid)) continue;
    const message=await queueMessage(channel,await conversation(channel,jid),body,{source:'admin_notice',key:`payment-review:${review.id}:decision-buttons-native-v3:${jid}`,interactive:reviewButtons(review.id)});
    if (message) queued++;
  }
  await fit.query("UPDATE fit_notifications SET message=$3 WHERE organization_id=$1 AND reference_id=$2 AND type='admin_payment_review'",[channel.organization_id,review.id,body]);
  console.log(JSON.stringify({reviewId:review.id,adminMessagesQueued:queued,paymentUnchanged:true}));
} finally {await db.end();await fit.end();}
