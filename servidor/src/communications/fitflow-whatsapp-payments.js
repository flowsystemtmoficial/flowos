import { fitflowPool } from '../db_fitflow.js';
import { communicationsPool as db } from './database.js';
import { prepareFitflowPix } from '../fitflow_pix.js';
import { classifyText } from './policies.js';
import { registeredAdmin } from './fitflow-admin-whatsapp.js';
import { queueMessage } from './repository.js';
import { receivePaymentReceipt } from './fitflow-payment-receipts.js';
import { identifiedMember,findMemberByName,rememberMemberName } from './fitflow-member-name.js';

export const paymentMember = identifiedMember;
const invoices = async (channel,member) => (await fitflowPool.query(`SELECT id,expected_amount,due_date,status FROM payments WHERE organization_id=$1 AND member_id=$2 AND type='monthly' AND status IN ('pending','late') AND expected_amount>0 ORDER BY due_date,id LIMIT 20`,[channel.organization_id,member.id])).rows;
export const paymentSendAllowed = async (channel,chat,message) => {
  const member=await paymentMember(channel,chat);
  return member && (await invoices(channel,member)).some(row=>row.id===message.payment_id);
};
export const handlePaymentMessage = async (channel,chat,message,services={prepare:prepareFitflowPix,receipt:receivePaymentReceipt}) => {
  if (await registeredAdmin(channel,chat.remote_jid) && chat.business_state?.kind!=='admin_public') return false;
  const selecting=chat.business_state?.kind==='billing_selection';
  const identifying=chat.business_state?.kind==='billing_identity';
  const changeName=message.kind==='text' && /^(trocar aluno|outro aluno|meu nome (e|é) |sou (o |a )?)/i.test(message.body.trim());
  const identityInput=message.kind==='text' && (identifying && !/^(menu|op[cç][oõ]es|parar|pare|stop)[.!\s]*$/i.test(message.body.trim()) || changeName);
  const billing=message.kind==='text' && chat.mode==='automatic' && (identityInput || classifyText(message.body)==='billing' || selecting && /^\d+$/.test(message.body.trim()));
  if (!billing && message.kind!=='attachment') return false;
  if (message.kind==='attachment' && !['billing_selection','billing_wait_receipt'].includes(chat.business_state?.kind) && !/comprovante|pagamento|mensalidade|paguei/i.test(message.body)) return false;
  if (billing && (await db.query("SELECT count(*)::int AS n FROM comm_messages WHERE conversation_id=$1 AND direction='out' AND source IN ('rules','handoff','payment') AND created_at>now()-interval '1 minute'",[chat.id])).rows[0].n>=6) return true;
  let member=await paymentMember(channel,chat);
  if (identityInput) {
    const name=message.body.trim().replace(/^(meu nome (e|é)|sou (o|a)?)\s+/i,'');
    const result=await findMemberByName(channel,name);
    member=result.member;
    if (!member) {
      await db.query("UPDATE comm_conversations SET app_identity='{}',business_state=$2 WHERE id=$1",[chat.id,{kind:'billing_identity'}]);
      const text=result.reason==='ambiguous' ? 'Encontrei mais de um cadastro com esse nome completo. Não consigo escolher uma mensalidade com segurança. Consulte suas faturas pelo aplicativo; para outro nome, digite o nome completo novamente.' : result.reason==='invalid' ? 'Me diga seu nome completo, incluindo nome e sobrenome, como está no cadastro do CT. 😊' : 'Não encontrei um aluno ativo com esse nome completo neste CT. Confira como ele está cadastrado e escreva o nome completo novamente. Você pode escrever MENU para voltar.';
      await queueMessage(channel,chat,text,{key:`reply:${message.id}`});
      return true;
    }
    await rememberMemberName(chat,member);
    await db.query("UPDATE comm_conversations SET business_state='{}' WHERE id=$1",[chat.id]);
    chat.business_state={};
  }
  if (!member) {
    if (billing) {
      await db.query('UPDATE comm_conversations SET business_state=$2 WHERE id=$1',[chat.id,{kind:'billing_identity'}]);
      await queueMessage(channel,chat,'Claro! 😊 Qual é seu *nome completo*, exatamente como está no cadastro do CT? Vou consultar suas mensalidades pelo nome que você informar.',{key:`reply:${message.id}`});
      return true;
    }
    await db.query('UPDATE comm_conversations SET business_state=$2 WHERE id=$1',[chat.id,{kind:'billing_identity'}]);
    await queueMessage(channel,chat,'Antes de vincular o comprovante, me diga seu *nome completo*, como está no cadastro do CT. Depois, envie o arquivo novamente.',{key:`reply:${message.id}`});
    return true;
  }
  const open=await invoices(channel,member);
  if (message.kind==='attachment') {
    const linked=chat.business_state?.paymentId;
    const payment=linked ? (await fitflowPool.query('SELECT id,expected_amount,due_date,status FROM payments WHERE id=$1 AND organization_id=$2 AND member_id=$3 AND type=\'monthly\'',[linked,channel.organization_id,member.id])).rows[0] : open.length===1 ? open[0] : null;
    try { await services.receipt(channel,chat,message,member,payment); }
    catch(err) {
      if (!/Arquivo|Envie/.test(err.message)) throw err;
      if (chat.mode==='automatic') await queueMessage(channel,chat,`${err.message}\nA confirmação do pagamento é feita automaticamente pelo Mercado Pago após a aprovação.`,{key:`reply:${message.id}`});
    }
    return true;
  }
  if (!open.length) {
    await db.query("UPDATE comm_conversations SET business_state='{}' WHERE id=$1",[chat.id]);
    await queueMessage(channel,chat,`${member.name}, não encontrei mensalidades em aberto no sistema. 😊\nPara consultar o histórico, entre no aplicativo. Escreva MENU para voltar.`,{key:`reply:${message.id}`});
    return true;
  }
  let payment=open.length===1 ? open[0] : null;
  if (selecting && /^\d+$/.test(message.body.trim())) payment=open.find(row=>row.id===chat.business_state.paymentIds?.[Number(message.body)-1]);
  if (!payment) {
    await db.query('UPDATE comm_conversations SET business_state=$2 WHERE id=$1',[chat.id,{kind:'billing_selection',paymentIds:open.map(row=>row.id)}]);
    const options=open.map((row,index)=>`*${index+1}* — ${(Number(row.expected_amount)/100).toLocaleString('pt-BR',{style:'currency',currency:'BRL'})} · vence em ${new Date(row.due_date).toLocaleDateString('pt-BR',{timeZone:channel.timezone})}`);
    await queueMessage(channel,chat,`${member.name}, qual mensalidade você quer pagar?\n${options.join('\n')}\nResponda com o número da opção ou escreva MENU.`,{key:`reply:${message.id}`});
    return true;
  }
  try {
    const pix=await services.prepare(channel.organization_id,member.id,payment.id);
    if (pix.isPaid) { await queueMessage(channel,chat,'Essa mensalidade já consta como paga no sistema. Escreva MENU para voltar.',{key:`reply:${message.id}`}); return true; }
    const amount=(Number(payment.expected_amount)/100).toLocaleString('pt-BR',{style:'currency',currency:'BRL'});
    await db.query('UPDATE comm_conversations SET business_state=$2 WHERE id=$1',[chat.id,{kind:'billing_wait_receipt',paymentId:payment.id,memberId:member.id}]);
    await queueMessage(channel,chat,`Prontinho, ${member.name}! 😊\nAqui está o Pix da sua mensalidade de *${amount}*.\n\nToque em *Copiar Pix* na mensagem abaixo e cole o código na opção *Pix copia e cola* do app do seu banco. Confira o valor e o beneficiário antes de confirmar.\n\nAssim que o Mercado Pago aprovar, sua mensalidade será atualizada automaticamente no sistema. ✅\n\nDepois de pagar, pode me enviar o comprovante por aqui? Eu encaminho ao administrador do CT como registro. Pode ser uma foto JPG/PNG ou PDF de até 5 MB.\n\nQualquer dúvida, é só me chamar. Bons treinos! 🥊`,{source:'payment',paymentId:payment.id,key:`pix:${message.id}:instructions`});
    await queueMessage(channel,chat,`*Pix copia e cola*\n${pix.pixCopiaECola}`,{source:'payment',paymentId:payment.id,key:`pix:${message.id}:code`});
  } catch(err) {
    await queueMessage(channel,chat,'Não consegui gerar o Pix agora. Você pode tentar novamente escrevendo *mensalidade* ou consultar as opções de pagamento no aplicativo. Nenhuma mensalidade foi quitada.',{key:`reply:${message.id}`});
  }
  return true;
};
