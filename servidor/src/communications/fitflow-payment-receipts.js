import { randomUUID } from 'node:crypto';
import { communicationsPool as db } from './database.js';
import { notifyOrgAdmins } from '../fitflow_notifications.js';
import { adminWhatsappRecipients } from './fitflow-admin-whatsapp.js';
import { evolution } from './evolution.js';
import { conversation,queueMessage,audit } from './repository.js';
import { saveMedia } from './media.js';

export const receivePaymentReceipt = async (channel,chat,message,member,payment,provider=evolution) => {
  const original=await db.query('SELECT media_id FROM comm_messages WHERE id=$1',[message.id]);
  let mediaId=original.rows[0]?.media_id;
  if (!mediaId) {
    const reference=message.media_reference;
    const metadata=reference?.message?.imageMessage || reference?.message?.documentMessage;
    if (!metadata || Number(metadata.fileLength)>5*1024*1024) throw new Error('Envie o comprovante como JPG, PNG ou PDF de até 5 MB.');
    const media=await provider.media(channel.instance,reference);
    mediaId=await saveMedia(channel,media.base64,media.mimetype || metadata.mimetype,media.fileName || metadata.fileName || 'comprovante');
    await db.query('UPDATE comm_messages SET media_id=$2 WHERE id=$1',[message.id,mediaId]);
  }
  const {rows}=await db.query(`INSERT INTO comm_payment_receipts(id,channel_id,conversation_id,message_id,member_id,payment_id,media_id)
    VALUES($1,$2,$3,$4,$5,$6,$7) ON CONFLICT(message_id) DO UPDATE SET message_id=excluded.message_id RETURNING *`,[randomUUID(),channel.id,chat.id,message.id,member.id,payment?.id || null,mediaId]);
  const receipt=rows[0];
  const amount=payment ? (Number(payment.expected_amount)/100).toLocaleString('pt-BR',{style:'currency',currency:'BRL'}) : 'mensalidade a identificar';
  const due=payment ? new Date(payment.due_date).toLocaleDateString('pt-BR',{timeZone:channel.timezone}) : 'a confirmar';
  const caption=`📎 *Comprovante recebido — conferir*\nAluno: ${member.name}\nMensalidade: ${amount}\nVencimento: ${due}\n${payment?.status==='paid' ? 'O financeiro já registra essa mensalidade como paga.' : 'O aluno enviou um comprovante. O pagamento é conferido automaticamente pelo Mercado Pago quando aprovado; o comprovante, por si só, não confirma a quitação.'}`;
  if (!receipt.notified_at) {
    await notifyOrgAdmins({organizationId:channel.organization_id,type:'admin_payment_receipt',title:'Comprovante de mensalidade recebido',message:caption,referenceId:receipt.id});
    for (const jid of await adminWhatsappRecipients(channel)) {
      await queueMessage(channel,await conversation(channel,jid),caption,{source:'admin_receipt',mediaId,key:`receipt:${receipt.id}:${jid}`,paymentId:payment?.id});
    }
    await db.query('UPDATE comm_payment_receipts SET notified_at=now() WHERE id=$1',[receipt.id]);
    await audit(channel,'contact','payment_receipt_received',{receiptId:receipt.id,paymentId:payment?.id || null});
  }
  await db.query("UPDATE comm_conversations SET service_status='open',service_summary=$2,followup_due_at=NULL WHERE id=$1",[chat.id,caption]);
  if (chat.mode==='automatic') {
    await queueMessage(channel,chat,'Recebi seu comprovante e encaminhei para o administrador do CT. 😊\nO Mercado Pago confirma o pagamento automaticamente no sistema quando aprovar. O comprovante fica como registro e não substitui essa confirmação.',{key:`reply:${message.id}`});
  }
};
