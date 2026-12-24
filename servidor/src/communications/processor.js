import { communicationsPool as db } from './database.js';
import { classifyText, localClock } from './policies.js';
import { getBusinessAdapter } from './adapters.js';
import { evolution } from './evolution.js';
import { audit, pauseConversation, queueMessage, scopedConversation, withConversationLock } from './repository.js';
import { allowQueuedSend } from './sending-policy.js';
import { answerPublicQuestion, interpretOpenQuestion, liveAiAvailable } from '../ai/live.js';
import { normalizedText } from './fitflow-public.js';
import { scheduleRequest, scheduleDayRequest } from './fitflow-schedule.js';
import { loadMedia } from './media.js';
import {resolveConversationButton} from './conversation-buttons.js';
import {whatsappAddresses} from './whatsapp-addresses.js';
import {whatsappDisplayBody} from './whatsapp-history.js';

export const processIncoming = async (channel, message) => withConversationLock(message.conversation_id, async lockClient => {
  const recorded=await db.query('SELECT processed_at FROM comm_messages WHERE id=$1',[message.id]);
  if (recorded.rows[0]?.processed_at) return;
  const chat = await scopedConversation(channel,message.conversation_id);
  const autonomous=getBusinessAdapter(channel.app).autonomous===true;
  let intent = message.kind === 'text' ? classifyText(message.body) : 'human';
  const contact = (await db.query('SELECT * FROM comm_contacts WHERE channel_id=$1 AND remote_jid=$2',[channel.id,chat.remote_jid])).rows[0];
  if (intent === 'optout') {
    await db.query('UPDATE comm_contacts SET opted_out=true WHERE channel_id=$1 AND remote_jid=ANY($2::text[])',[channel.id,whatsappAddresses(chat.remote_jid)]);
    await pauseConversation(chat.id,'Contato pediu para parar');
  } else if (channel.enabled && message.source !== 'whatsapp_disabled' && !contact?.opted_out) {
    if (channel.app === 'imobgrowth' || (channel.app === 'triforce' && !channel.ai_enabled)) {
      await db.query('UPDATE comm_messages SET processed_at=now() WHERE id=$1',[message.id]);
      return;
    }
    if (autonomous && chat.mode==='human' && ['Solicitação de atendimento','Áudio para conferência'].includes(chat.pending_reason)) {
      await db.query("UPDATE comm_conversations SET mode='automatic',pending_reason=NULL,service_status='open',followup_due_at=NULL WHERE id=$1",[chat.id]);
      await db.query("UPDATE comm_messages SET status='cancelled',processed_at=now() WHERE conversation_id=$1 AND source='handoff' AND status='queued'",[chat.id]);
      chat.mode='automatic'; chat.pending_reason=null;
    }
    const click=/^fga:(pick|page):([0-9a-f-]{36}):(\d{1,3})$/.exec(message.body);
    if (click && (chat.mode==='automatic' || await getBusinessAdapter(channel.app).adminAuthorized?.(channel,chat))) {
      const latest=await resolveConversationButton(channel,chat,message,click);
      const choices=latest?.interactive?.choices;
      const index=Number(click[3]);
      if (!latest) {
        const admin=await getBusinessAdapter(channel.app).adminAuthorized?.(channel,chat);
        await queueMessage(channel,chat,'Esse botão não está mais disponível. Me diga o que deseja fazer para eu continuar do ponto certo.',{source:admin?'admin':'rules',key:`reply:${message.id}`});
        await audit(channel,'contact','conversation_button_unavailable',{conversationId:chat.id,messageId:message.id});
        await db.query("UPDATE comm_messages SET processed_at=now(),body='Botão indisponível',display_body='Opção indisponível' WHERE id=$1",[message.id]);return;
      } else if (click[1]==='page' && index<Math.ceil(choices.length/2)) {
        await queueMessage(channel,chat,latest.body,{source:latest.source,key:`reply:${message.id}`,interactive:{choices,page:index}});
        await db.query('UPDATE comm_messages SET processed_at=now(),body=$2,display_body=$2 WHERE id=$1',[message.id,'Mais opções']);
        return;
      } else {message.body=choices[index].value;message.buttonSource=latest.source;}
      intent=classifyText(message.body);
      await db.query('UPDATE comm_messages SET body=$2,display_body=$3 WHERE id=$1',[message.id,message.body,choices[index].label]);
    }
    if (chat.mode==='automatic' && message.kind==='text' && normalizedText(message.body)==='testar botoes') {
      const adapter=getBusinessAdapter(channel.app);
      await queueMessage(channel,chat,`${await adapter.publicReply(channel,'menu')}\nTeste de botões`,{key:`reply:${message.id}`,source:'rules'});
      await db.query('UPDATE comm_messages SET processed_at=now() WHERE id=$1',[message.id]);
      return;
    }
    if (await getBusinessAdapter(channel.app).handleAdminMembers?.(channel,chat,message,lockClient)) {
      await db.query('UPDATE comm_messages SET processed_at=now() WHERE id=$1',[message.id]);
      return;
    }
    if (await getBusinessAdapter(channel.app).handleConversationContext?.(channel,chat,message,intent)) {
      await db.query('UPDATE comm_messages SET processed_at=now() WHERE id=$1',[message.id]);return;
    }
    if (chat.mode==='automatic' && chat.service_status==='resolved' && intent==='thanks') {
      await db.query('UPDATE comm_messages SET processed_at=now() WHERE id=$1',[message.id]);
      return;
    }
    if (await getBusinessAdapter(channel.app).handlePaymentPromise?.(channel,chat,message)) {
      await db.query('UPDATE comm_messages SET processed_at=now() WHERE id=$1',[message.id]);
      return;
    }
    if (await getBusinessAdapter(channel.app).handlePaymentReview?.(channel,chat,message,lockClient)) {
      await db.query('UPDATE comm_messages SET processed_at=now() WHERE id=$1',[message.id]);
      return;
    }
    if (chat.mode==='automatic' && await getBusinessAdapter(channel.app).handleAppAccess?.(channel,chat,message)) {
      await db.query('UPDATE comm_messages SET processed_at=now() WHERE id=$1',[message.id]);
      return;
    }
    if (chat.mode==='automatic' && await getBusinessAdapter(channel.app).handleDeparture?.(channel,chat,message)) {
      await db.query('UPDATE comm_messages SET processed_at=now() WHERE id=$1',[message.id]);
      return;
    }
    if (await getBusinessAdapter(channel.app).handlePaymentMessage?.(channel,chat,message)) {
      await db.query('UPDATE comm_messages SET processed_at=now() WHERE id=$1',[message.id]);
      return;
    }
    const menu = message.kind === 'text' && /^(menu|op[cç][oõ]es)[.!\s]*$/i.test(message.body.trim());
    if (menu && chat.mode === 'human' && chat.pending_reason === 'Solicitação de atendimento') {
      await db.query("UPDATE comm_conversations SET mode='automatic',pending_reason=NULL,updated_at=now() WHERE id=$1",[chat.id]);
      await db.query("UPDATE comm_messages SET status='cancelled',processed_at=now() WHERE conversation_id=$1 AND source='handoff' AND status='queued'",[chat.id]);
      await audit(channel,'contact','menu_resumed',{conversationId:chat.id});
      chat.mode = 'automatic';
    }
    if (chat.mode === 'automatic') {
      if (chat.service_status === 'resolved') await db.query("UPDATE comm_conversations SET service_status='open' WHERE id=$1",[chat.id]);
      const adapter = getBusinessAdapter(channel.app);
      const recent = await db.query(`SELECT count(*) FILTER(WHERE created_at>now()-interval '1 minute' AND source IN ('rules','handoff','admin','payment'))::int AS count,count(*)::int AS total FROM comm_messages WHERE conversation_id=$1
        AND direction='out' AND source<>'whatsapp_history'`,[chat.id]);
      const queueReply=(body,metadata={})=>queueMessage(channel,chat,recent.rows[0].total===0 && adapter.introduction && !body.includes('assistente virtual') ? `${adapter.introduction}\n\n${body}` : body,metadata);
      const explicitHuman=/atendente|humano|comprovante|ja paguei|desconto|negoci|contesta|reembolso|cancelar plano/i.test(message.body.normalize('NFD').replace(/[\u0300-\u036f]/g,'')) || message.body.trim() === '4';
      const adminResult=message.kind==='text' && recent.rows[0].count<6 && !explicitHuman && adapter.adminReply ? await adapter.adminReply(channel,chat,message) : null;
      if (!autonomous && !adminResult && !/^admin\b/i.test(message.body.trim()) && intent === 'human' && !explicitHuman && message.kind === 'text' && !chat.business_state?.kind) intent=await interpretOpenQuestion(channel,message) || 'human';
      const activeLead=chat.business_state?.kind === 'lead' && !['done',undefined].includes(chat.business_state.step);
      if (menu) await db.query("UPDATE comm_conversations SET business_state='{}' WHERE id=$1",[chat.id]);
      if (adminResult) {
        await db.query('UPDATE comm_conversations SET business_state=$2 WHERE id=$1',[chat.id,adminResult.active ? {kind:'admin'} : adminResult.publicMenu ? {kind:'admin_public'} : {}]);
        await queueReply(adminResult.publicMenu ? await adapter.publicReply(channel,'menu') : adminResult.text,{key:`reply:${message.id}`,source:adminResult.source || 'rules'});
      } else if (recent.rows[0].count < 6 && !menu && message.kind === 'text' && !explicitHuman && !['billing','app','thanks'].includes(intent) && (intent === 'lead' || activeLead) && adapter.leadReply) {
        const result=await adapter.leadReply(channel,activeLead ? chat.business_state : {},message.body);
        if (result.handoff && !autonomous) await pauseConversation(chat.id,'Solicitação de atendimento');
        await db.query(`UPDATE comm_conversations SET business_state=$2,service_summary=$3,service_status=$4,
          followup_due_at=CASE WHEN $4='resolved' THEN NULL WHEN $4='new_interest' THEN coalesce(followup_due_at,now()+interval '4 hours') ELSE followup_due_at END WHERE id=$1`,
          [chat.id,{...result.state,kind:'lead'},result.summary,result.handoff ? 'new_interest' : result.resolved ? 'resolved' : 'open']);
        if (result.handoff) await audit(channel,'contact','lead_ready',{conversationId:chat.id});
        await queueReply(result.text,{key:`reply:${message.id}`,source:result.handoff && !autonomous ? 'handoff' : 'rules'});
      } else if (recent.rows[0].count < 6 && !menu && message.kind === 'text' && !explicitHuman && !['billing','app','thanks','lead'].includes(intent) && !/plano|preco|valor|quanto|custa|endereco|localiza|onde fica|^2$/.test(normalizedText(message.body)) && adapter.scheduleReply && (scheduleRequest(message.body) || chat.business_state?.kind === 'schedule' && (chat.business_state.step!=='done' || scheduleDayRequest(message.body) || normalizedText(message.body)==='trocar dia'))) {
        const result=await adapter.scheduleReply(channel,chat.business_state?.kind==='schedule' ? chat.business_state : {},message.body);
        await db.query('UPDATE comm_conversations SET business_state=$2 WHERE id=$1',[chat.id,{...result.state,kind:'schedule'}]);
        await queueReply(result.text,{key:`reply:${message.id}`});
      } else if (recent.rows[0].count < 6 && !menu && !explicitHuman && ['app_check','resolution_check'].includes(chat.business_state?.kind) && /^(sim|consegui|deu certo|nao|nao consegui|obrigad[oa])[.!\s]*$/.test(normalizedText(message.body))) {
        const failed=/^n[aã]o/i.test(message.body);
        const app=chat.business_state.kind === 'app_check';
        if (failed && !autonomous) await pauseConversation(chat.id,'Solicitação de atendimento');
        await db.query("UPDATE comm_conversations SET business_state='{}',service_status=$2,service_summary=$3,followup_due_at=CASE WHEN $2='resolved' THEN NULL ELSE followup_due_at END WHERE id=$1",[chat.id,failed ? (autonomous ? 'open' : 'waiting_team') : 'resolved',failed ? (app ? 'Aluno precisa de ajuda para acessar o aplicativo.' : 'Contato ainda tem dúvida após a resposta automática.') : (app ? 'Contato confirmou acesso ao aplicativo.' : 'Contato confirmou que sua dúvida foi resolvida.')]);
        await queueReply(failed && autonomous ? 'Me diga o que aconteceu para eu orientar o próximo passo. Não envie sua senha por aqui. 😊' : failed ? 'Deixei seu pedido de ajuda com a equipe. Não envie sua senha por aqui. 💬' : 'Ótimo! 😊 Se precisar de algo, é só escrever *MENU*.',{key:`reply:${message.id}`,source:failed && !autonomous ? 'handoff' : 'rules'});
      } else if (intent === 'thanks' && recent.rows[0].count < 6 && channel.app === 'fitflow') {
        await db.query("UPDATE comm_conversations SET business_state='{}',service_status='resolved',followup_due_at=NULL WHERE id=$1",[chat.id]);
        await queueReply('Por nada! 😊 Quando precisar, é só escrever *MENU*. Bons treinos!',{key:`reply:${message.id}`});
      } else if (intent === 'human' && autonomous) {
        let aiReply=null;
        if (recent.rows[0].count<6 && message.kind==='text' && !explicitHuman && !chat.business_state?.kind && liveAiAvailable(channel) && adapter.aiPublicContext) {
          aiReply=await answerPublicQuestion(channel,message,await adapter.aiPublicContext(channel));
        }
        if (recent.rows[0].count<6) await queueReply(aiReply || await adapter.clarifyConversation?.(channel,chat,message) || await adapter.supportReply(channel,message),{key:`reply:${message.id}`});
      } else if (intent === 'human' && channel.app === 'fitflow') {
        await pauseConversation(chat.id,message.kind === 'audio' ? 'Áudio para conferência' : 'Solicitação de atendimento');
        const context=await db.query("SELECT body FROM comm_messages WHERE conversation_id=$1 AND direction='in' ORDER BY created_at DESC LIMIT 4",[chat.id]);
        await db.query('UPDATE comm_conversations SET service_summary=$2 WHERE id=$1',[chat.id,`${chat.service_summary ? `${chat.service_summary.slice(0,600)}\n` : ''}Mensagens recentes do contato (sem confirmação financeira): ${context.rows.reverse().map(row=>row.body.slice(0,200)).join(' / ').slice(0,900)}`]);
        if (recent.rows[0].count < 6) await queueReply(
          `Recebi sua mensagem e deixei seu pedido na fila da equipe. 💬\nO atendimento automático está pausado nesta conversa.${message.kind === 'text' ? '\nPara voltar às opções enquanto aguarda a equipe, escreva *MENU*.' : ''}`,
          {source:'handoff',key:`reply:${message.id}`});
      } else if (recent.rows[0].count < 6) {
        let reply=intent === 'billing' ? await adapter.billingReply?.(channel) : intent === 'app' ? await adapter.appReply?.(channel) : await adapter.publicReply?.(channel,message.body);
        if (reply) {
          if (intent === 'public' && !reply.includes('Como posso ajudar?')) { reply+='\n\nConsegui te ajudar? Responda *SIM* ou *NÃO*.'; await db.query('UPDATE comm_conversations SET business_state=$2 WHERE id=$1',[chat.id,{kind:'resolution_check'}]); }
          await queueReply(reply,{key:`reply:${message.id}`});
          if (intent === 'app') await db.query('UPDATE comm_conversations SET business_state=$2 WHERE id=$1',[chat.id,{kind:'app_check'}]);
        }
      }
    }
  }
  await db.query('UPDATE comm_messages SET processed_at=now() WHERE id=$1',[message.id]);
});

export const sendQueued = async (channel,message,provider = evolution,now = new Date()) => withConversationLock(message.conversation_id,async () => {
  const chat = await scopedConversation(channel,message.conversation_id);
  const fresh = (await db.query('SELECT * FROM comm_channels WHERE id=$1',[channel.id])).rows[0];
  const contact = (await db.query('SELECT * FROM comm_contacts WHERE channel_id=$1 AND remote_jid=$2',[channel.id,chat.remote_jid])).rows[0];
  const handoff = message.source === 'handoff' && chat.mode === 'human' && ['Solicitação de atendimento','Áudio para conferência'].includes(chat.pending_reason);
  if (!fresh.enabled) return;
  if (contact?.opted_out || (message.source === 'handoff' && !handoff) || (!['manual','admin_receipt','admin_notice','lead_greeting'].includes(message.source) && !handoff && chat.mode === 'human')) {
    await db.query("UPDATE comm_messages SET status='cancelled',processed_at=now() WHERE id=$1",[message.id]);
    return;
  }
  if (['admin','admin_receipt','admin_notice'].includes(message.source) && !await getBusinessAdapter(channel.app).adminAuthorized?.(fresh,chat)) {
    await db.query("UPDATE comm_messages SET status='cancelled',processed_at=now() WHERE id=$1",[message.id]);
    return;
  }
  if (fresh.state !== 'open') return;
  if (message.source==='promise_followup' && !await getBusinessAdapter(channel.app).paymentPromiseSendAllowed?.(fresh,chat,message,now)) {
    await db.query("UPDATE comm_messages SET status='cancelled',processed_at=now() WHERE id=$1",[message.id]);
    return;
  }
  if (message.source==='payment_review_notice' && !await getBusinessAdapter(channel.app).paymentReviewSendAllowed?.(fresh,chat,message)) {
    await db.query("UPDATE comm_messages SET status='cancelled',processed_at=now() WHERE id=$1",[message.id]);
    return;
  }
  if (message.source==='payment' && !await getBusinessAdapter(channel.app).paymentSendAllowed?.(fresh,chat,message)) {
    await db.query("UPDATE comm_messages SET status='cancelled',processed_at=now() WHERE id=$1",[message.id]);
    return;
  }
  let body = message.body;
  if (message.source === 'billing') {
    if ((await db.query("SELECT 1 FROM comm_payment_promises WHERE channel_id=$1 AND $2::uuid=ANY(payment_ids) AND (status IN ('waiting','queued') OR status IN ('asked','answered') AND (due_at AT TIME ZONE $3)::date=($4::timestamptz AT TIME ZONE $3)::date) LIMIT 1",[channel.id,message.payment_id,fresh.timezone,now])).rowCount) return;
    if ((await db.query("SELECT 1 FROM comm_payment_reviews WHERE channel_id=$1 AND status='pending' AND $2::uuid=ANY(payment_ids) LIMIT 1",[channel.id,message.payment_id])).rowCount) return;
    const contact=(await db.query('SELECT billing_paused FROM comm_contacts WHERE channel_id=$1 AND remote_jid=$2',[channel.id,chat.remote_jid])).rows[0];
    if (contact?.billing_paused) {
      await db.query("UPDATE comm_messages SET status='cancelled',processed_at=now() WHERE id=$1",[message.id]);
      return;
    }
    const clock = localClock(fresh.timezone,now);
    if (clock.hour !== 9) return;
    const payment = fresh.billing_enabled
      && await getBusinessAdapter(channel.app).validBilling(fresh,message,chat.remote_jid,clock.day);
    if (!payment) {
      await db.query("UPDATE comm_messages SET status='cancelled',processed_at=now() WHERE id=$1",[message.id]);
      return;
    }
    const recent = await db.query(`SELECT id FROM comm_messages WHERE channel_id=$1 AND conversation_id=$2
      AND source='billing' AND status IN ('sent','delivered','read','uncertain','sending')
      AND (coalesce(processed_at,created_at) AT TIME ZONE $3)::date = $4::date LIMIT 1`,[channel.id,chat.id,fresh.timezone,clock.day]);
    if (recent.rowCount) {
      await db.query("UPDATE comm_messages SET status='cancelled',processed_at=now() WHERE id=$1",[message.id]);
      return;
    }
    body = await getBusinessAdapter(channel.app).billingReminder(fresh,payment);
  }
  message.adminImmediate=Boolean(await getBusinessAdapter(channel.app).adminAuthorized?.(fresh,chat));
  if (!await allowQueuedSend(fresh,chat,message,now)) return;
  const claim = await db.query("UPDATE comm_messages SET status='sending',body=$2 WHERE id=$1 AND status='queued' RETURNING id",[message.id,body]);
  if (!claim.rowCount) return;
  let attemptedSend=false;
  try {
    if (message.source==='billing' && provider.validateRecipient && !await provider.validateRecipient(fresh.instance,chat.remote_jid)) {
      await db.query("UPDATE comm_messages SET status='failed',processed_at=now() WHERE id=$1",[message.id]);
      await audit(fresh,'worker','recipient_unavailable',{messageId:message.id,reason:'Número não encontrado no WhatsApp'});
      return;
    }
    attemptedSend=true;
    const result = message.media_id ? await provider.sendMedia(fresh.instance,chat.remote_jid,await loadMedia(fresh,message.media_id),body,message.adminImmediate?0:5000) : await provider.send(fresh.instance,chat.remote_jid,body,message.source,message);
    if (!result.key?.id) throw new Error('Envio sem confirmação do provedor.');
    await db.query("UPDATE comm_messages SET status='sent',provider_id=$2,display_body=coalesce(nullif($3,''),display_body),processed_at=now() WHERE id=$1",[message.id,result.key.id,whatsappDisplayBody(result)]);
  } catch (error) {
    if (!attemptedSend || [400,404,422].includes(error.httpStatus)) {
      await db.query("UPDATE comm_messages SET status='failed',processed_at=now() WHERE id=$1",[message.id]);
      await audit(fresh,'worker','send_rejected',{messageId:message.id,httpStatus:error.httpStatus});
      return;
    }
    await db.query("UPDATE comm_messages SET status='uncertain',processed_at=now() WHERE id=$1",[message.id]);
    await pauseConversation(chat.id,'Envio incerto: conferir no WhatsApp antes de reenviar');
  }
});
