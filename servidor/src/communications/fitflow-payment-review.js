import {randomUUID} from 'node:crypto';
import {communicationsPool as db} from './database.js';
import {fitflowPool as fit} from '../db_fitflow.js';
import {notifyOrgAdmins} from '../fitflow_notifications.js';
import {registeredAdmin,adminWhatsappRecipients} from './fitflow-admin-whatsapp.js';
import {identifiedMember,findMemberByName,rememberMemberName} from './fitflow-member-name.js';
import {normalizedText} from './fitflow-public.js';
import {monthlyReference} from './fitflow-billing-copy.js';
import {conversation,queueMessage,audit,scopedConversation} from './repository.js';
import {reviewButtons,decidePaymentReview} from './fitflow-review-decisions.js';

export const paymentClaim = text => !/\bnao\s+(?:(?:ja|ainda)\s+)?(?:paguei|fiz|efetuei|realizei|enviei|foi pago|foi efetuado)\b/.test(normalizedText(text)) && /\b(paguei|(?:ja fiz|efetuei|realizei|enviei) (?:o )?(?:pix|pagamento)|pagamento (?:ja )?(?:foi )?(?:feito|realizado|efetuado)|foi efetuado (?:o )?pagamento|ja (?:foi )?pago)\b/.test(normalizedText(text));
const safe = text => String(text||'').replace(/[\r\n*_`]/g,' ').slice(0,500);

export async function paymentReviewSendAllowed(channel,chat,message) {
  const match=/^payment-review:([0-9a-f-]{36}):(confirmed|rejected)$/.exec(message.dedupe_key||'');
  if (!match) return false;
  const review=(await db.query('SELECT * FROM comm_payment_reviews WHERE id=$1 AND channel_id=$2 AND conversation_id=$3 AND status=$4',[match[1],channel.id,chat.id,match[2]])).rows[0];
  const member=await identifiedMember(channel,chat);
  if (!review || member?.id!==review.member_id) return false;
  if (match[2]==='rejected') return !(await fit.query("SELECT id FROM payments WHERE organization_id=$1 AND member_id=$2 AND id=ANY($3::uuid[]) AND status='paid'",[channel.organization_id,member.id,review.payment_ids])).rowCount;
  if (!review.confirmed_payment_ids?.length) return false;
  const paid=await fit.query("SELECT id FROM payments WHERE organization_id=$1 AND member_id=$2 AND id=ANY($3::uuid[]) AND status='paid'",[channel.organization_id,member.id,review.confirmed_payment_ids]);
  return paid.rowCount===review.confirmed_payment_ids.length;
}

export async function openPaymentReview(channel,chat,message,member) {
  const existing=(await db.query("SELECT * FROM comm_payment_reviews WHERE channel_id=$1 AND conversation_id=$2 AND member_id=$3 AND status='pending' ORDER BY created_at LIMIT 1",[channel.id,chat.id,member.id])).rows[0];
  let payments=(await fit.query("SELECT id,reference_month,expected_amount,status FROM payments WHERE organization_id=$1 AND member_id=$2 AND type='monthly' AND status IN ('pending','late') AND expected_amount>0 ORDER BY due_date,id",[channel.organization_id,member.id])).rows;
  if (!payments.length) payments=(await fit.query("SELECT id,reference_month,expected_amount,status FROM payments WHERE organization_id=$1 AND member_id=$2 AND type='monthly' AND status='paid' AND paid_at>now()-interval '30 days' ORDER BY paid_at DESC LIMIT 1",[channel.organization_id,member.id])).rows;
  const review=existing || (await db.query("INSERT INTO comm_payment_reviews(id,channel_id,conversation_id,member_id,claim_message_id,claim_text,payment_ids) VALUES($1,$2,$3,$4,$5,$6,$7) ON CONFLICT(claim_message_id) DO UPDATE SET claim_text=comm_payment_reviews.claim_text RETURNING *",[randomUUID(),channel.id,chat.id,member.id,message.id,message.body,payments.map(p=>p.id)])).rows[0];
  await db.query("UPDATE comm_conversations SET business_state='{}',pending_reason='Conferência de pagamento com o mestre',service_status='waiting_team',service_summary=$2 WHERE id=$1",[chat.id,`${member.name} informou pagamento: ${safe(message.body)}. Aguardando conferência financeira do mestre.`]);
  await queueMessage(channel,chat,`${member.name}, obrigada por avisar! 😊 Vou conferir esse pagamento com o mestre. Assim que ele confirmar, volto por aqui para te avisar. Enquanto isso, os lembretes dessas mensalidades ficam pausados.`,{key:`payment-review:${review.id}:received`});
  const body=`💳 *Conferir pagamento informado pelo aluno*\n\n*Aluno:* ${safe(member.name)}\n*WhatsApp:* +${chat.remote_jid.split('@')[0]}\n*Mensagem:* ${safe(message.body)}\n\n*Mensalidades para conferência:*\n${payments.map(p=>`• ${monthlyReference(p.reference_month)||'Mês não cadastrado'} — ${(Number(p.expected_amount)/100).toLocaleString('pt-BR',{style:'currency',currency:'BRL'})} · ${p.status==='paid'?'paga no sistema':'em aberto'}`).join('\n')||'Nenhuma fatura encontrada.'}\n\nMestre, confira o recebimento. Toque em *Confirmar* para registrar o pagamento no FitFlow e avisar o aluno. Se houver mais de uma mensalidade, você escolherá qual recebeu. Toque em *Não pagou* se não localizou o pagamento; a fatura continuará em aberto e o aluno receberá uma orientação para enviar o comprovante.`;
  for(const jid of await adminWhatsappRecipients(channel)) {
    await queueMessage(channel,await conversation(channel,jid),body,{source:'admin_notice',key:`payment-review:${review.id}:admin:${jid}`,interactive:reviewButtons(review.id)});
  }
  if (!existing) await notifyOrgAdmins({organizationId:channel.organization_id,type:'admin_payment_review',title:'Aluno informou pagamento: conferir',message:body,referenceId:review.id});
  return review;
}

async function confirmReview(channel,chat,message,id) {
  const admin=await registeredAdmin(channel,chat.remote_jid);
  if (!admin) return true;
  const review=(await db.query('SELECT * FROM comm_payment_reviews WHERE id=$1 AND channel_id=$2',[id,channel.id])).rows[0];
  if (!review) {await queueMessage(channel,chat,'Conferência não encontrada neste CT.',{source:'admin',key:`reply:${message.id}`});return true;}
  if (review.status==='rejected') {await queueMessage(channel,chat,'Essa conferência já foi encerrada como não paga. Nenhuma alteração foi feita.',{source:'admin',key:`reply:${message.id}`});return true;}
  const paid=(await fit.query("SELECT id,reference_month FROM payments WHERE organization_id=$1 AND member_id=$2 AND id=ANY($3::uuid[]) AND status='paid'",[channel.organization_id,review.member_id,review.payment_ids])).rows;
  if (!paid.length) {
    await queueMessage(channel,chat,'Ainda não encontrei essas mensalidades como pagas no financeiro. Confira o recebimento e registre a baixa no FitFlow; depois toque novamente em Conferir no sistema. Nenhuma confirmação foi enviada ao aluno.',{source:'admin',key:`reply:${message.id}`,interactive:{choices:[{label:'Conferir no sistema',value:`CONFERIR PAGAMENTO ${id}`}],page:0}});
    return true;
  }
  const student=await scopedConversation(channel,review.conversation_id);
  const member=(await fit.query('SELECT name FROM members WHERE id=$1 AND organization_id=$2',[review.member_id,channel.organization_id])).rows[0];
  if (!member) throw new Error('Aluno da conferência não encontrado neste CT.');
  await db.query("UPDATE comm_payment_reviews SET status='confirmed',confirmed_at=now(),confirmed_by=$3,confirmed_payment_ids=$4 WHERE id=$1 AND channel_id=$2",[id,channel.id,admin.id,paid.map(p=>p.id)]);
  await queueMessage(channel,student,`${member.name}, conferimos com o mestre e o pagamento de ${paid.map(p=>monthlyReference(p.reference_month)||'sua mensalidade').join(', ')} está confirmado no sistema! ✅\n\nDesculpe pelo lembrete e pela confusão. Obrigada por avisar e pela paciência! Bons treinos! 🥊`,{source:'payment_review_notice',key:`payment-review:${id}:confirmed`});
  await db.query("UPDATE comm_conversations SET pending_reason=NULL,service_status='resolved',service_summary=$2 WHERE id=$1 AND pending_reason='Conferência de pagamento com o mestre'",[student.id,'Pagamento conferido pelo mestre no sistema; retorno ao aluno registrado.']);
  await audit(channel,admin.email,'payment_review_confirmed',{reviewId:id,paymentIds:paid.map(p=>p.id)});
  await queueMessage(channel,chat,'Pagamento conferido no sistema. O retorno ao aluno foi colocado na fila de envio.',{source:'admin',key:`reply:${message.id}`});
  return true;
}

export async function handlePaymentReview(channel,chat,message,lockClient) {
  if (message.kind!=='text') return false;
  if (/^(confirmar|nao pagou)[.!\s]*$/.test(normalizedText(message.body)) && await registeredAdmin(channel,chat.remote_jid)) {
    const notice=(await db.query("SELECT interactive FROM comm_messages WHERE channel_id=$1 AND conversation_id=$2 AND direction='out' AND source='admin_notice' AND status IN ('sent','delivered','read') AND interactive IS NOT NULL ORDER BY created_at DESC LIMIT 1",[channel.id,chat.id])).rows[0];
    const id=/^CONFIRMAR PAGAMENTO ([0-9a-f-]{36})$/.exec(notice?.interactive?.choices?.[0]?.value||'')?.[1];
    const review=id && (await db.query("SELECT 1 FROM comm_payment_reviews WHERE id=$1 AND channel_id=$2 AND status='pending'",[id,channel.id])).rowCount;
    await queueMessage(channel,chat,review?'Use um dos botões abaixo para decidir essa conferência. Confirmar registra a mensalidade como paga; Não pagou mantém a pendência e pede o comprovante.':'Abra a mensagem de conferência correspondente e toque em um dos botões. Nenhuma mensalidade foi alterada.',{source:'admin',key:`reply:${message.id}`,interactive:review?reviewButtons(id):undefined});
    return true;
  }
  const decision=/^(confirmar pagamento|nao pagou) ([0-9a-f-]{36})(?: ([0-9a-f-]{36}))?$/.exec(normalizedText(message.body));
  if (decision) return decidePaymentReview(channel,chat,message,decision[2],decision[1]==='nao pagou'?'reject':'confirm',decision[3],lockClient);
  const command=/^conferir pagamento ([0-9a-f-]{36})$/.exec(normalizedText(message.body));
  if (command) return confirmReview(channel,chat,message,command[1]);
  if (chat.mode!=='automatic' || await registeredAdmin(channel,chat.remote_jid)) return false;
  const state=chat.business_state;
  const identifying=state?.kind==='payment_review_name';
  const claimed=paymentClaim(message.body)||message.contextualPaymentClaim===true;
  if (!claimed && !identifying) return false;
  if (identifying && normalizedText(message.body)==='menu') return false;
  let member=await identifiedMember(channel,chat);
  if (identifying && !claimed) {
    member=(await findMemberByName(channel,message.body)).member;
    if (member) await rememberMemberName(chat,member);
  }
  if (!member) {
    await db.query('UPDATE comm_conversations SET business_state=$2 WHERE id=$1',[chat.id,{kind:'payment_review_name',claim:identifying?state.claim:message.body,claimMessageId:identifying?state.claimMessageId:message.id}]);
    await queueMessage(channel,chat,'Obrigada por avisar! Vou conferir com o mestre. 😊 Antes, me diga seu *nome completo*, como está no cadastro do CT, para localizar a mensalidade correta.',{key:`reply:${message.id}`});
    return true;
  }
  if (!identifying && state?.kind==='billing_wait_receipt' && state.memberId===member.id) {
    const payment=(await fit.query("SELECT status FROM payments WHERE id=$1 AND organization_id=$2 AND member_id=$3 AND type='monthly'",[state.paymentId,channel.organization_id,member.id])).rows[0];
    const pixSent=(await db.query("SELECT 1 FROM comm_messages WHERE channel_id=$1 AND conversation_id=$2 AND payment_id=$3 AND source='payment' AND dedupe_key LIKE 'pix:%:code' AND status IN ('sent','delivered','read') AND coalesce(processed_at,created_at)<=$4 LIMIT 1",[channel.id,chat.id,state.paymentId,message.created_at])).rowCount;
    if (payment && pixSent) {
      await queueMessage(channel,chat,`${member.name}, obrigada por avisar! 😊 Pode me enviar o comprovante por aqui? Pode ser uma foto JPG/PNG ou PDF de até 5 MB. Eu encaminho ao administrador do CT como registro.\n\n${payment.status==='paid'?'Essa mensalidade já consta como paga no sistema. ✅':'Assim que o Mercado Pago aprovar o pagamento, sua mensalidade será atualizada automaticamente no sistema.'}`,{key:`reply:${message.id}`});
      await db.query("UPDATE comm_conversations SET service_status='open',service_summary=$2 WHERE id=$1 AND channel_id=$3",[chat.id,`${member.name} informou que pagou após receber o Pix; solicitado comprovante. A confirmação depende do financeiro.`,channel.id]);
      return true;
    }
  }
  await openPaymentReview(channel,chat,identifying?{...message,id:state.claimMessageId,body:state.claim}:message,member);
  return true;
}
