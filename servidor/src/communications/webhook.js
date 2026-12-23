import express from 'express';
import { randomUUID } from 'node:crypto';
import { communicationsPool as db, requireCommunications } from './database.js';
import { normalizeEvent, validSecret } from './policies.js';
import { conversation, withConversationTransaction } from './repository.js';
import {plainText} from './evolution.js';
import {whatsappDisplayBody} from './whatsapp-history.js';

export const evolutionWebhook = express.Router();
/** Produtos que reagem a mensagem recebida (ex.: ImobGrowth cria o lead). app → função(channel, {jid,name,text}). */
export const inboundHooks = new Map();
evolutionWebhook.post('/', async (req,res) => {
  if (!validSecret(req.headers['x-evolution-secret'],process.env.EVOLUTION_WEBHOOK_SECRET)) return res.sendStatus(401);
  try {
    requireCommunications();
    const { rows } = await db.query('SELECT * FROM comm_channels WHERE instance=$1',[req.body.instance]);
    const channel = rows[0];
    if (!channel) return res.sendStatus(404);
    const event = normalizeEvent(req.body);
    if (event.event === 'CONNECTION_UPDATE') {
      await db.query('UPDATE comm_channels SET state=$2,updated_at=now() WHERE id=$1',[channel.id,String(event.data.state || 'disconnected').slice(0,30)]);
    } else if (event.event === 'MESSAGES_UPDATE') {
      const updates = Array.isArray(req.body.data) ? req.body.data : [event.data];
      for (const update of updates.slice(0,100)) {
        const id = update.key?.id || update.keyId;
        const state = update.update?.status ?? update.status;
        const status = ({ 2:'sent',3:'delivered',4:'read',DELIVERY_ACK:'delivered',READ:'read',SERVER_ACK:'sent' })[state];
        if (id && status) await db.query(`UPDATE comm_messages SET status=$3 WHERE channel_id=$1 AND provider_id=$2
          AND status NOT IN ('read','cancelled') AND NOT(status='delivered' AND $3='sent')`,[channel.id,id,status]);
      }
    } else if (!event.ignored) {
      const chat = await conversation(channel,event.jid);
      let received = false;
      await withConversationTransaction(chat.id,async client => {
        const pushName = req.body?.data?.pushName || event.data?.pushName;
        if (!event.fromMe && pushName && typeof pushName === 'string' && pushName.trim()) {
          await client.query("UPDATE comm_conversations SET contact_name=$2, updated_at=now() WHERE id=$1 AND (contact_name IS NULL OR contact_name ~ '^[0-9+ ]+$')", [chat.id, pushName.trim().slice(0, 120)]);
        }
        const display=whatsappDisplayBody(event.data)||event.body;
        if(event.fromMe)await client.query('UPDATE comm_messages SET display_body=$3 WHERE channel_id=$1 AND provider_id=$2',[channel.id,event.providerId,display]);
        if (event.fromMe && !event.historical) {
          const known = await client.query('SELECT id FROM comm_messages WHERE channel_id=$1 AND provider_id=$2',[channel.id,event.providerId]);
          if (known.rowCount) return;
          const list=event.data.message?.listMessage;
          const botMenu=list?.sections?.[0]?.rows?.length===6 && list.sections[0].rows.every((row,index)=>row.rowId===`fga:menu:${index+1}`);
          const interactive=event.data.message?.interactiveMessage || event.data.message?.viewOnceMessage?.message?.interactiveMessage;
          const buttons=interactive?.nativeFlowMessage?.buttons;
          if (buttons?.length===1 && buttons[0].name==='cta_copy') {
            let pix;
            try { pix=JSON.parse(buttons[0].buttonParamsJson).copy_code; } catch {}
            if (typeof pix==='string' && pix.startsWith('000201')) {
              const echoed=await client.query("UPDATE comm_messages SET provider_id=$4,status='sent',processed_at=now() WHERE channel_id=$1 AND conversation_id=$2 AND body=$3 AND source='payment' AND status IN ('sending','uncertain') RETURNING id",[channel.id,chat.id,`*Pix copia e cola*\n${pix}`,event.providerId]);
              if (echoed.rowCount) return;
            }
          }
          if (buttons?.length) {
            let reference;
            try {
              const ids=buttons.map(button=>JSON.parse(button.buttonParamsJson).id);
              reference=/^fga:(?:pick|page):([0-9a-f-]{36}):\d+$/.exec(ids[0])?.[1];
              if (!ids.every(id=>new RegExp(`^fga:(?:pick|page):${reference}:\\d+$`).test(id))) reference=null;
            } catch {}
            if (reference) {
              const echoed=await client.query("UPDATE comm_messages SET provider_id=$4,status='sent',processed_at=now() WHERE id=$1 AND channel_id=$2 AND conversation_id=$3 AND status IN ('sending','uncertain') AND source IN ('rules','admin','admin_notice','billing','promise_followup') RETURNING id",[reference,channel.id,chat.id,event.providerId]);
              if (echoed.rowCount) return;
            }
          }
          let botButtons=false;
          if (buttons?.length===3) {
            try { botButtons=buttons.every((button,index)=>button.name==='quick_reply' && JSON.parse(button.buttonParamsJson).id===['fga:menu:1','fga:menu:2','fga:menu:5'][index]); } catch {}
          }
          const menuPrefix=botMenu ? list.description : botButtons && interactive.body?.text?.startsWith('*Como posso ajudar?*\n\n') ? interactive.body.text.slice('*Como posso ajudar?*\n\n'.length).trimEnd() : null;
          if (typeof menuPrefix==='string' && menuPrefix.length>0) {
            const echoedMenu=await client.query(`UPDATE comm_messages SET provider_id=$3,status='sent',processed_at=now()
              WHERE id=(SELECT id FROM comm_messages WHERE channel_id=$1 AND conversation_id=$2
              AND status IN ('sending','uncertain') AND source='rules' AND left(body,length($4))=$4 ORDER BY created_at LIMIT 1) RETURNING id`,
            [channel.id,chat.id,event.providerId,menuPrefix]);
            if (echoedMenu.rowCount) return;
          }
          const echoed = await client.query(`UPDATE comm_messages SET provider_id=$3,status='sent',processed_at=now()
            WHERE id=(SELECT id FROM comm_messages WHERE channel_id=$1 AND conversation_id=$2
              AND status IN ('sending','uncertain') AND source <> 'whatsapp' AND regexp_replace(body,'\\*+([^*\\n]+)\\*+','\\1','g')=$4 ORDER BY created_at LIMIT 1) RETURNING id`,
          [channel.id,chat.id,event.providerId,plainText(event.body)]);
          if (echoed.rowCount) return;
        }
        const inserted = await client.query(`INSERT INTO comm_messages(id,channel_id,conversation_id,provider_id,direction,kind,body,status,source,processed_at,media_reference,provider_jid,display_body)
          VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13) ON CONFLICT DO NOTHING RETURNING id`,
        [randomUUID(),channel.id,chat.id,event.providerId,event.fromMe ? 'out' : 'in',event.kind,event.body,
          event.fromMe ? 'sent' : 'received',event.historical ? 'whatsapp_history' : channel.enabled ? 'whatsapp' : 'whatsapp_disabled',(event.fromMe || event.historical) ? new Date() : null,event.media,event.jid,display]);
        if (event.fromMe && !event.historical && inserted.rowCount) {
          await client.query("UPDATE comm_conversations SET mode='human',pending_reason='Resposta pelo WhatsApp',service_status='waiting_team',followup_due_at=coalesce(followup_due_at,now()+interval '4 hours'),updated_at=now() WHERE id=$1",[chat.id]);
        }
        received = !event.fromMe && !event.historical && inserted.rowCount > 0;
      });
      const hook=received && inboundHooks.get(channel.app);
      // A mensagem já está gravada: falha aqui não pode fazer a Evolution reenviar.
      if (hook) await hook(channel,{jid:event.jid,name:req.body?.data?.pushName,text:event.body})
        .catch(err=>console.error('[Evolution webhook] pós-recebimento:',err.message));
    }
    return res.sendStatus(200);
  } catch (err) {
    console.error('[Evolution webhook]',err.message);
    return res.sendStatus(503);
  }
});
