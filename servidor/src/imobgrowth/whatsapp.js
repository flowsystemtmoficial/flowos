// ImobGrowth — WhatsApp da imobiliária dentro do CRM, sobre o módulo de comunicação (Evolution).
// Sem robô: o número só recebe, vira lead e permite a resposta manual.

import { loadEntryStage, openKeys } from './stages.js';
import { communicationsConfigured, communicationsPool } from '../communications/database.js';
import { audit, ensureChannel, getChannel, queueMessage, withConversationLock } from '../communications/repository.js';
import { connectChannel } from '../communications/channel-connection.js';
import { evolution } from '../communications/evolution.js';
import { whatsappAddresses, whatsappAddressKey } from '../communications/whatsapp-addresses.js';
import { cleanLeadInput, imobError } from './core.js';
import { logLeadEvent, markResponded } from './crm.js';
import { assignByRotation, brokerScope, requireManager } from './team.js';

const APP = 'imobgrowth';
const WINDOW_MS = 24 * 60 * 60 * 1000;
const PUSH_EVERY_MS = 10 * 60 * 1000;

const digits = (value) => String(value ?? '').replace(/\D/g, '');

/** Telefone sem o 55, para comparar o que foi digitado à mão com o número do WhatsApp. */
export function localPhone(value) {
  const d = digits(value);
  return (d.length === 12 || d.length === 13) && d.startsWith('55') ? d.slice(2) : d;
}

/** Mesmo contato: 8 últimos dígitos (o 9º dígito varia) e o mesmo DDD quando os dois têm. */
export function samePhone(a, b) {
  const x = localPhone(a);
  const y = localPhone(b);
  if (x.length < 8 || y.length < 8 || x.slice(-8) !== y.slice(-8)) return false;
  return x.length < 10 || y.length < 10 || x.slice(0, 2) === y.slice(0, 2);
}

export function leadJid(phone) {
  let d = digits(phone);
  if (d.length === 10 || d.length === 11) d = `55${d}`;
  return d.length >= 12 && d.length <= 15 ? `${d}@s.whatsapp.net` : null;
}

export function createImobWhatsapp({ db, getImobTenant, toClient, ensureSchema, onNewLead, onNewMessage, onInbound, comm = communicationsPool }) {
  const scope = (tenantId) => ({ app: APP, organizationId: tenantId });
  const channelOf = (tenantId) => (communicationsConfigured() ? getChannel(scope(tenantId)) : null);
  const lastPush = new Map();

  function requireConfigured() {
    if (!communicationsConfigured()) throw imobError('WhatsApp ainda não está disponível neste servidor.', 503);
  }

  async function refreshState(channel) {
    let state;
    try {
      const res = await evolution.connectionState(channel.instance);
      state = res.instance?.state || res.state || 'disconnected';
    } catch {
      return channel.state;
    }
    await comm.query('UPDATE comm_channels SET state=$2,updated_at=now() WHERE id=$1', [channel.id, String(state).slice(0, 30)]);
    return state;
  }

  async function getWhatsapp(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    if (!communicationsConfigured()) return { available: false, state: 'disconnected', autoLead: true };
    const channel = await channelOf(ctx.tenant.id);
    let state = channel?.state ?? 'disconnected';
    if (channel?.enabled && state !== 'open') state = await refreshState(channel);
    return { available: true, state: channel?.enabled ? state : 'disconnected', autoLead: channel?.public_info?.autoLead !== false };
  }

  async function connectWhatsapp(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    requireConfigured();
    const channel = await ensureChannel(scope(ctx.tenant.id));
    await comm.query('UPDATE comm_channels SET enabled=true WHERE id=$1', [channel.id]);
    const { state, base64 } = await connectChannel(channel, String(ctx.user.id), args.replace === true);
    // A troca de número desliga o canal no meio do caminho.
    await comm.query('UPDATE comm_channels SET enabled=true WHERE id=$1', [channel.id]);
    return { state, base64 };
  }

  async function disconnectWhatsapp(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const channel = await channelOf(ctx.tenant.id);
    if (!channel) return true;
    await evolution.logout(channel.instance).catch((err) => {
      if (err.httpStatus !== 404) throw imobError('Não foi possível desconectar agora. Tente de novo.', 502);
    });
    await comm.query("UPDATE comm_channels SET enabled=false,state='disconnected',updated_at=now() WHERE id=$1", [channel.id]);
    await comm.query("UPDATE comm_messages SET status='cancelled',processed_at=now() WHERE channel_id=$1 AND status='queued'", [channel.id]);
    await audit(channel, String(ctx.user.id), 'whatsapp_disconnected');
    return true;
  }

  async function setAutoLead(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    requireConfigured();
    const channel = await ensureChannel(scope(ctx.tenant.id));
    await comm.query('UPDATE comm_channels SET public_info=$2,updated_at=now() WHERE id=$1',
      [channel.id, { ...channel.public_info, autoLead: args.enabled === true }]);
    return true;
  }

  /** O corretor só abre a conversa dos próprios leads. */
  async function leadChat(req, args) {
    const ctx = await getImobTenant(req, args);
    const res = await db.query('SELECT * FROM ig_leads WHERE id = $1 AND tenant_id = $2', [args.leadId, ctx.tenant.id]);
    const lead = res.rows[0];
    const mine = brokerScope(ctx);
    if (!lead || (mine && lead.assigned_to !== mine)) throw imobError('Lead não encontrado.', 404);
    const channel = await channelOf(ctx.tenant.id);
    const jid = leadJid(lead.phone);
    if (!channel?.enabled || !jid) return { ctx, lead, channel, chat: null };
    const chat = (await comm.query(
      `SELECT * FROM comm_conversations WHERE channel_id=$1 AND remote_jid=ANY($2::text[]) AND merged_into IS NULL
        ORDER BY updated_at DESC LIMIT 1`,
      [channel.id, whatsappAddresses(jid)],
    )).rows[0] ?? null;
    return { ctx, lead, channel, chat };
  }

  const inChat = 'channel_id=$1 AND (conversation_id=$2 OR conversation_id IN (SELECT id FROM comm_conversations WHERE channel_id=$1 AND merged_into=$2))';

  async function replyBlock(channel, chat) {
    if (channel.state !== 'open') return 'O WhatsApp da imobiliária está desconectado.';
    const contact = (await comm.query('SELECT opted_out FROM comm_contacts WHERE channel_id=$1 AND remote_jid=$2',
      [channel.id, chat.remote_jid])).rows[0];
    if (contact?.opted_out) return 'O contato pediu para não receber mensagens.';
    const last = (await comm.query(
      `SELECT max(created_at) AS at FROM comm_messages WHERE ${inChat} AND direction='in' AND source IN ('whatsapp','whatsapp_disabled')`,
      [channel.id, chat.id])).rows[0]?.at;
    // Mesma trava do envio (sending-policy.js): evita bloqueio do número por disparo ativo.
    if (!last || Date.now() - new Date(last).getTime() > WINDOW_MS) {
      return 'O cliente não escreve há mais de 24 horas. Use o botão do WhatsApp para retomar pelo celular.';
    }
    return null;
  }

  async function listLeadMessages(req, args = {}) {
    const { channel, chat } = await leadChat(req, args);
    if (!channel?.enabled) return { connected: false, messages: [], blocked: null };
    if (!chat) return { connected: true, messages: [], blocked: 'Ainda não há conversa com este número.' };
    const messages = (await comm.query(
      `SELECT * FROM (SELECT id, direction, kind, coalesce(display_body,body) AS body, status,
              coalesce(provider_timestamp,created_at) AS at
         FROM comm_messages WHERE ${inChat} AND status<>'cancelled' ORDER BY at DESC LIMIT 100) m ORDER BY at`,
      [channel.id, chat.id])).rows;
    return { connected: true, messages: messages.map(toClient), blocked: await replyBlock(channel, chat) };
  }

  async function sendLeadMessage(req, args = {}) {
    requireConfigured();
    const { ctx, lead, channel, chat } = await leadChat(req, args);
    const body = String(args.text ?? '').trim();
    if (!body || body.length > 4000) throw imobError('Escreva a mensagem (até 4.000 caracteres).');
    if (!channel?.enabled || !chat) throw imobError('Ainda não há conversa com este número.');
    await withConversationLock(chat.id, async () => {
      const blocked = await replyBlock(channel, chat);
      if (blocked) throw imobError(blocked);
      await comm.query("UPDATE comm_conversations SET mode='human',assigned_to=$2,updated_at=now() WHERE id=$1", [chat.id, String(ctx.user.id)]);
      const message = await queueMessage(channel, chat, body, { source: 'manual' });
      await audit(channel, String(ctx.user.id), 'manual_reply', { conversationId: chat.id, messageId: message.id });
    });
    await markResponded(db, ctx.tenant.id, lead.id);
    // Respondeu um contato novo: avança da primeira etapa para a segunda.
    const [first, second] = openKeys(ctx.tenant);
    if (second && lead.status === first) {
      await db.query('UPDATE ig_leads SET status = $3, updated_at = NOW() WHERE id = $1 AND tenant_id = $2', [lead.id, ctx.tenant.id, second]);
      await logLeadEvent(db, ctx.tenant.id, lead.id, 'status', second);
    }
    return true;
  }

  /** Chamado pelo webhook da Evolution a cada mensagem nova recebida de um cliente. */
  async function receiveMessage(channel, { jid, name, text }) {
    if (!channel.enabled) return;
    await ensureSchema();
    const tenant = (await db.query("SELECT id, name, email FROM ig_tenants WHERE id = $1 AND status = 'active'",
      [channel.organization_id])).rows[0];
    if (!tenant) return;
    const phone = localPhone(jid.split('@')[0]);
    const candidates = await db.query(
      `SELECT id, phone, assigned_to FROM ig_leads
        WHERE tenant_id = $1 AND source <> 'whatsapp_click'
          AND right(regexp_replace(COALESCE(phone, ''), '[^0-9]', '', 'g'), 8) = $2
        ORDER BY created_at DESC LIMIT 20`,
      [tenant.id, phone.slice(-8)],
    );
    const known = candidates.rows.find((l) => samePhone(l.phone, phone));
    const assist = (leadId) => onInbound?.({ tenantId: tenant.id, leadId, channel, jids: whatsappAddresses(jid), text });
    if (known) {
      assist(known.id);
      if (Date.now() - (lastPush.get(known.id) ?? 0) < PUSH_EVERY_MS) return;
      lastPush.set(known.id, Date.now());
      onNewMessage?.({ tenant, leadId: known.id, assignee: known.assigned_to });
      return;
    }
    if (channel.public_info?.autoLead === false) return;
    const lead = cleanLeadInput({ name: name || phone, phone, message: text || null }, 'whatsapp');
    const res = await db.query(
      `INSERT INTO ig_leads (tenant_id, name, phone, message, source, external_id, status)
       VALUES ($1, $2, $3, $4, 'whatsapp', $5, $6)
       ON CONFLICT (tenant_id, source, external_id) WHERE external_id IS NOT NULL DO NOTHING
       RETURNING id`,
      [tenant.id, lead.name, lead.phone, lead.message, whatsappAddressKey(jid), await loadEntryStage(db, tenant.id)],
    );
    if (!res.rows.length) return;
    const assignee = await assignByRotation(db, tenant.id, res.rows[0].id);
    onNewLead?.({ tenant, lead, leadId: res.rows[0].id, propertyTitle: null, assignee, emailed: true });
    assist(res.rows[0].id);
  }

  return {
    queries: { 'imob:getWhatsapp': getWhatsapp, 'imob:listLeadMessages': listLeadMessages },
    mutations: {
      'imob:connectWhatsapp': connectWhatsapp,
      'imob:disconnectWhatsapp': disconnectWhatsapp,
      'imob:setWhatsappAutoLead': setAutoLead,
      'imob:sendLeadMessage': sendLeadMessage,
    },
    receiveMessage,
  };
}
