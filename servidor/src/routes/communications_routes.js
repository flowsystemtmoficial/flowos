import { communicationsConfigured, communicationsPool as db } from '../communications/database.js';
import { enqueueDepartureLabel } from '../communications/business-labels.js';
import { requireFitflowAdmin } from '../communications/access.js';
import { audit, ensureChannel, getChannel, pauseConversation, queueMessage, scopedConversation, withConversationLock } from '../communications/repository.js';
import { normalizePhone } from '../communications/policies.js';
import { evolution } from '../communications/evolution.js';
import { getBusinessAdapter } from '../communications/adapters.js';
import { runDemo } from '../ai/demo.js';
import { liveAiAvailable } from '../ai/live.js';
import { connectChannel } from '../communications/channel-connection.js';
import { loadMedia } from '../communications/media.js';
import {listAdminNumbers,addAdminNumber,removeAdminNumber} from '../communications/fitflow-admin-numbers.js';
import {syncWhatsappHistory,syncWhatsappProfiles} from '../communications/whatsapp-history.js';
import {instagramQueries,instagramMutations,instagramActions} from './instagram_routes.js';
import {instagramChunks,requireInstagramReply,syncInstagramProfile} from '../communications/instagram/delivery.js';

const channelFor = async (req,args={}) => {
  const scope=await requireFitflowAdmin(req);
  if(!args.conversationId)return ensureChannel(scope);
  const channel=(await db.query('SELECT ch.* FROM comm_channels ch JOIN comm_conversations c ON c.channel_id=ch.id WHERE c.id=$1 AND ch.app=$2 AND ch.organization_id=$3',[args.conversationId,scope.app,scope.organizationId])).rows[0];
  if(!channel)throw Object.assign(new Error('Conversa não encontrada neste CT.'),{statusCode:404});return channel;
};
const visibleMessage="m.status<>'cancelled' AND NOT(m.source='billing' AND m.status IN ('queued','failed'))";
const messageTime="coalesce(m.provider_timestamp,CASE WHEN m.direction='out' THEN m.processed_at END,m.created_at)";
const configuration = channel => ({ configured:true,enabled:channel.enabled,billingEnabled:channel.billing_enabled,
  state:channel.state,timezone:channel.timezone,publicInfo:channel.public_info,aiMode:liveAiAvailable(channel) ? 'live' : 'demo',aiEnabled:channel.ai_enabled });
const text = (value,max = 4000) => {
  if (typeof value !== 'string' || !value.trim() || value.length > max) throw new Error('Texto inválido.');
  return value.trim();
};
export const communicationsQueries = {
  ...instagramQueries,
  'communications:getAdminWhatsappNumbers': async req => {
    const scope=await requireFitflowAdmin(req),channel=await ensureChannel(scope);
    return listAdminNumbers(scope,channel);
  },
  'communications:getAttachment': async (req,args) => {
    const channel=await channelFor(req);
    const message=(await db.query('SELECT media_id FROM comm_messages WHERE channel_id=$1 AND id=$2',[channel.id,args.messageId])).rows[0];
    if (!message?.media_id) throw new Error('Anexo não encontrado neste CT.');
    const media=await loadMedia(channel,message.media_id);
    if (!media) throw new Error('Anexo indisponível.');
    return {mime:media.mime,filename:media.filename,base64:media.bytes.toString('base64')};
  },
  'communications:listBillingContacts': async (req,args) => {
    const channel = await channelFor(req);
    const members = await getBusinessAdapter(channel.app).members(channel,args?.search || '');
    const contacts = (await db.query('SELECT member_id,consent_at,opted_out FROM comm_contacts WHERE channel_id=$1',[channel.id])).rows;
    return members.map(member => { const contact = contacts.find(row => row.member_id === member.id);
      return { ...member,consentAt:contact?.consent_at || null,optedOut:contact?.opted_out || false }; });
  },
  'cts:getVzapsConfig': async req => {
    const config = await communicationsQueries['communications:getConfig'](req);
    return { provider:'evolution',vzapsEnabled:config.enabled,
      vzapsClientTokenConfigured:false,vzapsClientSecretConfigured:false,vzapsInstanceTokenConfigured:false,
      vzapsLateMessageTemplate:'',vzapsPendingMessageTemplate:'',connectionState:config.state };
  },
  'communications:getConfig': async req => {
    const scope = await requireFitflowAdmin(req);
    if (!communicationsConfigured()) return { configured:false,enabled:false,billingEnabled:false,state:'unconfigured',aiMode:'demo' };
    const channel = await getChannel(scope);
    return channel ? configuration(channel) : { configured:true,enabled:false,billingEnabled:false,state:'disconnected',publicInfo:{},aiMode:'demo' };
  },
  'communications:listConversations': async (req,args={}) => {
    const scope=await requireFitflowAdmin(req);
    if(!['all','whatsapp','instagram'].includes(args.provider||'whatsapp'))throw new Error('Canal inválido.');
    const channels=(await db.query("SELECT id FROM comm_channels WHERE app=$1 AND organization_id=$2 AND ($3='all' OR provider=$3)",[scope.app,scope.organizationId,args.provider||'whatsapp'])).rows.map(row=>row.id);
    const rows = (await db.query(`SELECT c.id,c.remote_jid AS "remoteJid",ch.provider,c.mode,c.pending_reason AS "pendingReason",c.updated_at AS "updatedAt",
      c.app_identity->>'name' AS "memberName",c.contact_name AS "contactName",c.profile_picture_url AS "profilePictureUrl",c.departed,c.service_status AS "serviceStatus",c.service_summary AS "serviceSummary",c.assigned_to AS "assignedTo",c.followup_due_at AS "followupDueAt",
      ct.opted_out AS "optedOut",ct.consent_at AS "consentAt",ct.member_id AS "memberId",
      (SELECT count(*)::int FROM comm_messages m WHERE m.channel_id=c.channel_id AND (m.conversation_id=c.id OR m.conversation_id IN (SELECT id FROM comm_conversations WHERE channel_id=c.channel_id AND merged_into=c.id)) AND m.direction='in' AND m.status='received' AND ${visibleMessage}) AS "unreadCount",
      (SELECT CASE WHEN m.kind='text' THEN replace(coalesce(m.display_body,m.body),'*','') WHEN m.kind='audio' THEN 'Áudio' ELSE 'Anexo' END
        FROM comm_messages m WHERE m.channel_id=c.channel_id AND (m.conversation_id=c.id OR m.conversation_id IN (SELECT id FROM comm_conversations WHERE channel_id=c.channel_id AND merged_into=c.id))
        AND ${visibleMessage} ORDER BY ${messageTime} DESC,m.id DESC LIMIT 1) AS "lastBody",
      (SELECT max(${messageTime}) FROM comm_messages m WHERE m.channel_id=c.channel_id AND (m.conversation_id=c.id OR m.conversation_id IN (SELECT id FROM comm_conversations WHERE channel_id=c.channel_id AND merged_into=c.id)) AND ${visibleMessage}) AS "lastMessageAt"
      FROM comm_conversations c JOIN comm_channels ch ON ch.id=c.channel_id LEFT JOIN comm_contacts ct ON ct.channel_id=c.channel_id AND ct.remote_jid=c.remote_jid
      WHERE c.channel_id=ANY($1::uuid[]) AND c.merged_into IS NULL ORDER BY "lastMessageAt" DESC NULLS LAST,c.updated_at DESC LIMIT 100`,[channels])).rows;

    // Se houver conversas do Instagram sem nome ou foto, busca em background para atualizar
    for (const r of rows) {
      if (r.provider === 'instagram' && (!r.contactName || !r.profilePictureUrl)) {
        const match = /^instagram:(\d+):(\d+)$/.exec(r.remoteJid || '');
        if (match) {
          (async () => {
            try {
              const ch = (await db.query('SELECT * FROM comm_channels WHERE app=$1 AND organization_id=$2 AND provider=$3', [scope.app, scope.organizationId, 'instagram'])).rows[0];
              if (ch) await syncInstagramProfile(ch, { id: r.id }, match[2]);
            } catch (_) {}
          })();
        }
      }
    }
    return rows;
  },
  'communications:getConversation': async (req,args) => {
    const channel=await channelFor(req,args),chat=await scopedConversation(channel,args.conversationId);
    const contact=(await db.query('SELECT opted_out FROM comm_contacts WHERE channel_id=$1 AND remote_jid=$2',[channel.id,chat.remote_jid])).rows[0];
    return {id:chat.id,memberName:chat.app_identity?.name || null,contactName:chat.contact_name,profilePictureUrl:chat.profile_picture_url,departed:chat.departed,mode:chat.mode,serviceStatus:chat.service_status,serviceSummary:chat.service_summary,assignedTo:chat.assigned_to,followupDueAt:chat.followup_due_at,optedOut:contact?.opted_out || false};
  },
  'communications:listMessages': async (req,args) => {
    const channel = await channelFor(req,args);
    const chat = await scopedConversation(channel,args.conversationId);
    await db.query(`UPDATE comm_messages SET status='read' WHERE channel_id=$1 AND (conversation_id=$2 OR conversation_id IN (SELECT id FROM comm_conversations WHERE channel_id=$1 AND merged_into=$2)) AND direction='in' AND status='received'`, [channel.id, chat.id]);
    return (await db.query(`SELECT id,direction,kind,replace(coalesce(display_body,body),'*','') AS body,status,source,interactive,display_buttons AS "displayButtons",media_id AS "mediaId",${messageTime} AS "createdAt",
      CASE WHEN direction='out' AND status IN ('sent','delivered','read') THEN coalesce(provider_timestamp,processed_at) END AS "sentAt" FROM
      (SELECT m.* FROM comm_messages m WHERE channel_id=$1 AND (conversation_id=$2 OR conversation_id IN (SELECT id FROM comm_conversations WHERE channel_id=$1 AND merged_into=$2)) AND ${visibleMessage} ORDER BY ${messageTime} DESC,m.id DESC LIMIT 100) m ORDER BY ${messageTime},m.id`,[channel.id,chat.id])).rows;
  },
  'communications:getDashboard': async req => {
    const channel = await channelFor(req);
    const [digests,health,counts,service] = await Promise.all([
      db.query('SELECT day,summary FROM comm_digests WHERE channel_id=$1 ORDER BY day DESC LIMIT 7',[channel.id]),
      db.query('SELECT heartbeat_at AS "heartbeatAt" FROM comm_worker_health WHERE id=1'),
      db.query(`SELECT count(*) FILTER(WHERE status='uncertain')::int AS uncertain,
        count(*) FILTER(WHERE status='queued')::int AS queued FROM comm_messages WHERE channel_id=$1`,[channel.id]),
      db.query(`SELECT count(*) FILTER(WHERE service_status='new_interest')::int AS "newInterests",
        count(*) FILTER(WHERE service_status='waiting_team')::int AS "waitingTeam",
        count(*) FILTER(WHERE service_status<>'resolved' AND followup_due_at<now())::int AS overdue,
        count(*) FILTER(WHERE service_status='resolved')::int AS resolved FROM comm_conversations WHERE channel_id=$1 AND merged_into IS NULL`,[channel.id]),
    ]);
    return { digests:digests.rows,heartbeatAt:health.rows[0]?.heartbeatAt || null,...counts.rows[0],...service.rows[0] };
  },
  'ai:getConfig': async req => {
    const channel=await channelFor(req);
    return { provider:'gemini',mode:liveAiAvailable(channel) ? 'live' : 'demo',realConversationsEnabled:liveAiAvailable(channel),dataProcessingApproved:process.env.AI_REAL_DATA_APPROVED === 'true',configured:Boolean(process.env.GEMINI_API_KEY),
      model:process.env.GEMINI_MODEL || 'gemini-2.5-flash',audioConfigured:!process.env.AI_DEMO_AUDIO_PATH || Boolean(process.env.AI_DEMO_AUDIO_SHA256) };
  },
  'ai:getUsage': async req => {
    const channel = await channelFor(req);
    return (await db.query(`SELECT count(*)::int AS requests,coalesce(sum(input_tokens),0)::int AS "inputTokens",
      coalesce(sum(output_tokens),0)::int AS "outputTokens" FROM ai_usage WHERE channel_id=$1
      AND (created_at AT TIME ZONE $2)::date=(now() AT TIME ZONE $2)::date`,[channel.id,channel.timezone])).rows[0];
  },
};
export const communicationsMutations = {
  ...instagramMutations,
  'communications:addAdminWhatsappNumber': async (req,args) => {
    const scope=await requireFitflowAdmin(req),channel=await ensureChannel(scope);
    return addAdminNumber(scope,channel,args);
  },
  'communications:removeAdminWhatsappNumber': async (req,args) => {
    const scope=await requireFitflowAdmin(req),channel=await ensureChannel(scope);
    return removeAdminNumber(scope,channel,args);
  },
  'communications:createAdminWhatsappCode': async req => {
    await requireFitflowAdmin(req);
    throw Object.assign(new Error('O acesso administrativo agora é automático pelo telefone cadastrado. Envie ADMIN pelo WhatsApp do administrador.'),{statusCode:409});
  },
  'communications:updateConversationService': async (req,args) => {
    const scope=await requireFitflowAdmin(req),channel=await channelFor(req,args);
    const chat=await scopedConversation(channel,args.conversationId);
    if (args.status !== undefined && !['open','new_interest','waiting_team','resolved'].includes(args.status)) throw new Error('Situação inválida.');
    if (args.assignMe !== undefined && typeof args.assignMe !== 'boolean') throw new Error('Responsável inválido.');
    if (args.departed !== undefined && typeof args.departed !== 'boolean') throw new Error('Status de saída inválido.');
    if (args.returnInHours !== undefined && (!Number.isInteger(args.returnInHours) || args.returnInHours<1 || args.returnInHours>168)) throw new Error('Prazo deve estar entre 1 e 168 horas.');
    await withConversationLock(chat.id,async () => {
      if (args.departed !== undefined) {
        await db.query('UPDATE comm_conversations SET departed=$2,followup_due_at=CASE WHEN $2 THEN NULL ELSE followup_due_at END,updated_at=now() WHERE id=$1',[chat.id,args.departed]);
        if(channel.provider!=='instagram')await enqueueDepartureLabel(channel,chat.id);
      }
      await db.query(`UPDATE comm_conversations SET service_status=coalesce($2,service_status),
        assigned_to=CASE WHEN $3::boolean=true THEN $4 ELSE assigned_to END,
        followup_due_at=CASE WHEN $2='resolved' THEN NULL WHEN $5::int IS NOT NULL THEN now()+make_interval(hours=>$5::int) ELSE followup_due_at END,
        mode=CASE WHEN $2='resolved' THEN 'automatic' ELSE mode END,
        pending_reason=CASE WHEN $2='resolved' THEN NULL ELSE pending_reason END,
        business_state=CASE WHEN $2='resolved' THEN '{}'::jsonb ELSE business_state END,updated_at=now() WHERE id=$1`,
        [chat.id,args.status || null,args.assignMe ?? false,scope.actor,args.returnInHours ?? null]);
      if (args.status === 'resolved') await db.query("UPDATE comm_messages SET status='cancelled',processed_at=now() WHERE conversation_id=$1 AND direction='out' AND status='queued' AND source<>'manual'",[chat.id]);
      await audit(channel,scope.actor,'service_updated',{conversationId:chat.id,status:args.status || null,departed:args.departed,returnInHours:args.returnInHours || null});
    });
    return {success:true};
  },
  'cts:updateVzapsConfig': async (req,args) => {
    await requireFitflowAdmin(req);
    if (args.vzapsLateMessageTemplate || args.vzapsPendingMessageTemplate) throw Object.assign(new Error('Configure o atendimento na nova recepção digital. Templates VZaps não são utilizados.'),{ statusCode:400 });
    return communicationsMutations['communications:updateConfig'](req,{ enabled:args.vzapsEnabled });
  },
  'communications:updateConfig': async (req,args) => {
    const scope = await requireFitflowAdmin(req), channel = await ensureChannel(scope);
    const timezone = args.timezone || channel.timezone;
    new Intl.DateTimeFormat('en',{ timeZone:timezone }).format();
    const info = { ...channel.public_info };
    for (const key of ['hours','plans','appUrl']) if (args.publicInfo?.[key] !== undefined) info[key] = String(args.publicInfo[key]).trim().slice(0,1000);
    if (info.appUrl && new URL(info.appUrl).protocol !== 'https:') throw new Error('O link do aplicativo deve usar HTTPS.');
    for (const key of ['enabled','billingEnabled']) if (args[key] !== undefined && typeof args[key] !== 'boolean') throw new Error('Configuração inválida.');
    if (args.aiEnabled !== undefined && (typeof args.aiEnabled !== 'boolean' || (args.aiEnabled && process.env.AI_REAL_DATA_APPROVED !== 'true'))) throw new Error('IA real requer modalidade de processamento aprovada no servidor.');
    await db.query(`UPDATE comm_channels SET enabled=$2,billing_enabled=$3,timezone=$4,public_info=$5,updated_at=now() WHERE id=$1`,
    [channel.id,args.enabled ?? channel.enabled,args.billingEnabled ?? channel.billing_enabled,timezone,info]);
    if (args.aiEnabled !== undefined) await db.query('UPDATE comm_channels SET ai_enabled=$2 WHERE id=$1',[channel.id,args.aiEnabled]);
    await audit(channel,scope.actor,'configuration_updated');
    return configuration(await getChannel(scope));
  },
  'communications:setConversationMode': async (req,args) => {
    const scope = await requireFitflowAdmin(req),channel = await channelFor(req,args);
    const chat = await scopedConversation(channel,args.conversationId);
    if (!['automatic','human'].includes(args.mode)) throw new Error('Modo inválido.');
    await withConversationLock(chat.id,async () => {
      await db.query(`UPDATE comm_conversations SET mode=$2,pending_reason=$3,
        assigned_to=CASE WHEN $2='human' THEN $4 ELSE assigned_to END,
        service_status=CASE WHEN $2='human' THEN 'waiting_team' WHEN service_status='waiting_team' THEN 'open' ELSE service_status END,
        followup_due_at=CASE WHEN $2='human' THEN coalesce(followup_due_at,now()+interval '4 hours') ELSE followup_due_at END,updated_at=now() WHERE id=$1`,[chat.id,args.mode,args.mode === 'human' ? 'Administrador assumiu' : null,scope.actor]);
      await audit(channel,scope.actor,'conversation_mode',{ conversationId:chat.id,mode:args.mode });
    });
    return { success:true };
  },
  'communications:sendReply': async (req,args) => {
    const scope = await requireFitflowAdmin(req),channel = await channelFor(req,args);
    const chat = await scopedConversation(channel,args.conversationId);
    const body = text(args.text);
    return withConversationLock(chat.id,async () => {
      await pauseConversation(chat.id,'Administrador assumiu');
      await db.query('UPDATE comm_conversations SET assigned_to=$2 WHERE id=$1',[chat.id,scope.actor]);
      const contact = (await db.query('SELECT opted_out FROM comm_contacts WHERE channel_id=$1 AND remote_jid=$2',[channel.id,chat.remote_jid])).rows[0];
      if (contact?.opted_out || channel.state !== 'open') throw new Error('Envio bloqueado: contato saiu ou canal desativado.');
      if(channel.provider==='instagram'){
        await requireInstagramReply(channel,chat);
        for(const part of instagramChunks(body))await queueMessage(channel,chat,part,{source:'manual'});
        await audit(channel,scope.actor,'instagram_manual_reply',{conversationId:chat.id});
        return {success:true,status:'queued'};
      }
      const message = await queueMessage(channel,chat,body,{ source:'manual' });
      await audit(channel,scope.actor,'manual_reply',{ conversationId:chat.id,messageId:message.id });
      return { success:true,status:'queued' };
    });
  },
  'communications:markAsRead': async (req,args) => {
    const channel = await channelFor(req,args);
    const chat = await scopedConversation(channel,args.conversationId);
    await db.query(`UPDATE comm_messages SET status='read' WHERE channel_id=$1 AND (conversation_id=$2 OR conversation_id IN (SELECT id FROM comm_conversations WHERE channel_id=$1 AND merged_into=$2)) AND direction='in' AND status='received'`, [channel.id, chat.id]);
    return { success: true };
  },
  'communications:recordConsent': async (req,args) => {
    const scope = await requireFitflowAdmin(req),channel = await ensureChannel(scope);
    const phone = normalizePhone(args.phone), source = text(args.source,500);
    if (!phone || !args.memberId || args.attested !== true) throw new Error('Informe aluno, telefone com DDI e confirme a autorização de contato.');
    await getBusinessAdapter(channel.app).verifyMember(channel,args.memberId,phone);
    await db.query(`INSERT INTO comm_contacts(channel_id,remote_jid,member_id,consent_at,consent_source,consent_actor)
      VALUES($1,$2,$3,now(),$4,$5) ON CONFLICT(channel_id,remote_jid) DO UPDATE
      SET member_id=$3,consent_at=now(),consent_source=$4,consent_actor=$5`,[channel.id,`${phone}@s.whatsapp.net`,args.memberId,source,scope.actor]);
    await audit(channel,scope.actor,'contact_consent',{ memberId:args.memberId });
    return { success:true };
  },
};
export const communicationsActions = {
  ...instagramActions,
  'communications:syncConversation': async (req,args) => {
    const channel=await channelFor(req,args),chat=await scopedConversation(channel,args.conversationId);
    if(channel.provider==='instagram') {
      const match=/^instagram:(\d+):(\d+)$/.exec(chat.remote_jid);
      if(match) {
        await syncInstagramProfile(channel,chat,match[2]);
        return {synced:true};
      }
      return {synced:false,reason:'As DMs recebidas após a conexão são atualizadas pelo webhook.'};
    }
    if(channel.state!=='open')return {synced:false};
    try {
      const pic = await evolution.profilePictureUrl(channel.instance, chat.remote_jid);
      if (pic) await db.query('UPDATE comm_conversations SET profile_picture_url=$2, updated_at=now() WHERE id=$1', [chat.id, pic]);
    } catch (_) {}
    const result=await syncWhatsappHistory(channel,chat.id);
    await syncWhatsappProfiles(channel).catch(()=>{});
    return {synced:true,...result};
  },
  'communications:getConnectionQr': async req => {
    const channel = await channelFor(req);
    let connection;
    try {
      connection = await evolution.connectionState(channel.instance);
    } catch (err) {
      if (err.httpStatus === 404) {
        const result = await evolution.connect(channel.instance);
        const current = await evolution.connectionState(channel.instance).catch(() => ({}));
        const state = current.instance?.state || current.state || 'connecting';
        await db.query('UPDATE comm_channels SET state=$2,updated_at=now() WHERE id=$1',[channel.id,state]);
        return { state,code:result.code || result.qrcode?.code || null,base64:result.base64 || result.qrcode?.base64 || null };
      }
      throw err;
    }
    const state = connection.instance?.state || connection.state || 'disconnected';
    await db.query('UPDATE comm_channels SET state=$2,updated_at=now() WHERE id=$1',[channel.id,state]);
    if (state === 'open') return { state,code:null,base64:null };
    try {
      const result = await evolution.request(`/instance/connect/${encodeURIComponent(channel.instance)}`,null,'GET');
      return { state,code:result.code || null,base64:result.base64 || result.qrcode?.base64 || null };
    } catch (err) {
      if (err.httpStatus === 404) {
        const result = await evolution.connect(channel.instance);
        return { state: 'connecting',code:result.code || result.qrcode?.code || null,base64:result.base64 || result.qrcode?.base64 || null };
      }
      throw err;
    }
  },
  'communications:connect': async (req,args) => {
    const scope = await requireFitflowAdmin(req),channel = await ensureChannel(scope);
    if (args?.replaceConnection!==undefined && typeof args.replaceConnection!=='boolean') throw new Error('Opção de troca de WhatsApp inválida.');
    return connectChannel(channel,scope.actor,args?.replaceConnection===true);
  },
  'ai:runDemo': async (req,args) => {
    if (Object.keys(args || {}).some(key => !['token','scenario'].includes(key))) throw new Error('A demonstração aceita apenas cenários fictícios cadastrados.');
    return runDemo(await channelFor(req),args.scenario);
  },
};
