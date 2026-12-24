// ImobGrowth — MCP por imobiliária: o gestor pergunta aos próprios dados pelo Claude ou ChatGPT.
//
// Só leitura, sempre filtrado pelo tenant dono do token. Telefone, e-mail, mensagens e anotações de cliente
// não saem daqui, porque as respostas vão para um serviço de terceiro. Não confundir com src/mcp_server.js,
// que opera a VPS.

import crypto from 'node:crypto';
import { Server } from '@modelcontextprotocol/sdk/server/index.js';
import { StreamableHTTPServerTransport } from '@modelcontextprotocol/sdk/server/streamableHttp.js';
import { CallToolRequestSchema, ListToolsRequestSchema } from '@modelcontextprotocol/sdk/types.js';

import { imobError } from './core.js';
import { loadDashboard } from './deals.js';
import { buildOpportunities, loadFunnelLeads } from './home.js';
import { activeStages, openKeys } from './stages.js';
import { requireManager } from './team.js';

/** Aditivo. Espelhado em scripts/migrations/imobgrowth.sql. Só o hash do token é guardado. */
export const IMOB_MCP_SQL = `
ALTER TABLE ig_tenants ADD COLUMN IF NOT EXISTS mcp_token_hash VARCHAR(64);
CREATE UNIQUE INDEX IF NOT EXISTS uq_ig_tenants_mcp_token ON ig_tenants(mcp_token_hash) WHERE mcp_token_hash IS NOT NULL;
`;

const hashToken = (token) => crypto.createHash('sha256').update(token).digest('hex');
const firstName = (name) => {
  const first = String(name || '').trim().split(/\s+/)[0] || '';
  // Lead de WhatsApp sem nome é gravado com o telefone no lugar.
  return /^\p{L}/u.test(first) ? first : 'sem nome';
};
const clamp = (value, fallback, max) => Math.min(Math.max(Math.trunc(Number(value)) || fallback, 1), max);

const periodDays = (args) => clamp(args.periodo_dias, 180, 365);
const conversion = ({ leads, closed }) => (leads ? Math.round((closed / leads) * 1000) / 10 : 0);
const PERIOD_INPUT = {
  type: 'object',
  properties: { periodo_dias: { type: 'integer', description: 'Período em dias (padrão 180, máximo 365).' } },
};

const TOOLS = [
  {
    name: 'desempenho_corretores',
    description: 'Por corretor: leads, fechados, conversão, vendas (VGV), comissão e tempo de resposta. '
      + 'Leads, fechados e conversão contam quem chegou no período; VGV e comissão contam propostas aceitas no período. '
      + 'Vendas inclui locações aceitas.',
    inputSchema: PERIOD_INPUT,
  },
  {
    name: 'origem_vendas',
    description: 'De onde vêm os clientes e os fechamentos: leads, fechados e conversão por origem, e os motivos de perda. '
      + 'Conta quem chegou no período. Origens: form (site), whatsapp, olx (portal), integracao, manual (digitado pela equipe).',
    inputSchema: PERIOD_INPUT,
  },
  {
    name: 'imoveis_sem_visita',
    description: 'Imóveis disponíveis sem visita marcada no período. A visita é ligada ao imóvel pelo imóvel de interesse do lead.',
    inputSchema: PERIOD_INPUT,
  },
  {
    name: 'resumo_funil',
    description: 'Números do funil por finalidade (venda, aluguel, temporada): leads por etapa, parados e sem retorno agendado.',
    inputSchema: { type: 'object', properties: {} },
  },
  {
    name: 'leads_parados',
    description: 'Atendimentos em andamento sem movimentação há N dias ou sem primeira resposta.',
    inputSchema: {
      type: 'object',
      properties: {
        dias: { type: 'integer', description: 'Mínimo de dias sem movimentação (padrão 7).' },
        somente_sem_resposta: { type: 'boolean', description: 'Só quem ainda não recebeu a primeira resposta.' },
      },
    },
  },
  {
    name: 'listar_imoveis',
    description: 'Imóveis da carteira.',
    inputSchema: {
      type: 'object',
      properties: {
        finalidade: { type: 'string', enum: ['sale', 'rent', 'season'] },
        status: { type: 'string', enum: ['available', 'reserved', 'sold', 'rented', 'hidden'] },
        bairro: { type: 'string' },
      },
    },
  },
  {
    name: 'agenda',
    description: 'Visitas e retornos pendentes, incluindo atrasados.',
    inputSchema: { type: 'object', properties: { dias: { type: 'integer', description: 'Quantos dias à frente (padrão 7).' } } },
  },
  {
    name: 'propostas_pendentes',
    description: 'Propostas aguardando decisão.',
    inputSchema: { type: 'object', properties: {} },
  },
];

export function createImobMcp({ db, getImobTenant, ensureSchema }) {
  async function getMcp(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    return { active: Boolean(ctx.tenant.mcp_token_hash) };
  }

  /** Gera o endereço (mostrado uma vez). Gerar de novo desliga o anterior. */
  async function createMcpToken(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    const token = crypto.randomBytes(32).toString('hex');
    await db.query('UPDATE ig_tenants SET mcp_token_hash = $2, updated_at = NOW() WHERE id = $1', [ctx.tenant.id, hashToken(token)]);
    return { path: `/api/imobgrowth/mcp/${token}` };
  }

  async function revokeMcpToken(req, args = {}) {
    const ctx = await getImobTenant(req, args);
    requireManager(ctx);
    await db.query('UPDATE ig_tenants SET mcp_token_hash = NULL, updated_at = NOW() WHERE id = $1', [ctx.tenant.id]);
    return true;
  }

  async function tenantByToken(token) {
    if (!/^[a-f0-9]{64}$/.test(String(token || ''))) return null;
    await ensureSchema();
    const res = await db.query("SELECT * FROM ig_tenants WHERE mcp_token_hash = $1 AND status = 'active'", [hashToken(token)]);
    return res.rows[0] ?? null;
  }

  const stageName = (tenant, key) => activeStages(tenant).find((s) => s.key === key)?.name ?? key;

  const handlers = {
    async desempenho_corretores(tenant, args) {
      const dias = periodDays(args);
      const { brokers, totals } = await loadDashboard(db, tenant, dias);
      return {
        periodo_dias: dias,
        corretores: brokers.map((b) => ({
          corretor: b.name,
          leads: b.leads,
          fechados: b.closed,
          conversao_percentual: conversion(b),
          vgv: b.volume,
          comissao: b.commission,
          comissao_do_corretor: b.brokerCommission,
          sem_resposta: b.unanswered,
          tempo_mediano_resposta_minutos: b.responseMinutes ?? null,
        })),
        totais: { vendas: totals.sales, vgv: totals.volume, comissao: totals.commission },
      };
    },

    async origem_vendas(tenant, args) {
      const dias = periodDays(args);
      const { sources, lostReasons } = await loadDashboard(db, tenant, dias);
      return {
        periodo_dias: dias,
        origens: sources.map((s) => ({ origem: s.source, leads: s.leads, fechados: s.closed, conversao_percentual: conversion(s) })),
        motivos_de_perda: lostReasons.map((r) => ({ motivo: r.reason, quantidade: r.count })),
      };
    },

    async imoveis_sem_visita(tenant, args) {
      const res = await db.query(
        `SELECT p.title, p.purpose, p.property_type, p.neighborhood, p.city, p.price, p.created_at,
                (SELECT COUNT(*)::int FROM ig_leads l
                  WHERE l.tenant_id = p.tenant_id AND l.property_id = p.id AND l.source <> 'whatsapp_click') AS leads
           FROM ig_properties p
          WHERE p.tenant_id = $1 AND p.status = 'available'
            AND NOT EXISTS (SELECT 1 FROM ig_tasks k
                              JOIN ig_leads l ON l.id = k.lead_id AND l.tenant_id = k.tenant_id
                             WHERE k.tenant_id = p.tenant_id AND k.kind = 'visit' AND l.property_id = p.id
                               AND k.due_at >= NOW() - make_interval(days => $2))
          ORDER BY p.created_at LIMIT 100`,
        [tenant.id, periodDays(args)],
      );
      return res.rows;
    },

    async resumo_funil(tenant) {
      const leads = await loadFunnelLeads(db, tenant.id);
      return buildOpportunities(leads, activeStages(tenant), openKeys(tenant));
    },

    async leads_parados(tenant, args) {
      const res = await db.query(
        `SELECT * FROM (
           SELECT l.name, l.status, l.source, l.created_at, l.first_response_at, p.title AS property,
                  GREATEST(l.updated_at, (SELECT MAX(e.created_at) FROM ig_lead_events e
                                           WHERE e.tenant_id = l.tenant_id AND e.lead_id = l.id)) AS moved_at,
                  EXISTS (SELECT 1 FROM ig_tasks k WHERE k.tenant_id = l.tenant_id AND k.lead_id = l.id AND k.done_at IS NULL) AS has_task
             FROM ig_leads l LEFT JOIN ig_properties p ON p.id = l.property_id AND p.tenant_id = l.tenant_id
            WHERE l.tenant_id = $1 AND l.source <> 'whatsapp_click' AND l.status = ANY($2::text[])
         ) x
         WHERE CASE WHEN $4 THEN first_response_at IS NULL ELSE moved_at <= NOW() - make_interval(days => $3) END
         ORDER BY moved_at LIMIT 50`,
        [tenant.id, openKeys(tenant), clamp(args.dias, 7, 3650), args.somente_sem_resposta === true],
      );
      return res.rows.map((r) => ({
        cliente: firstName(r.name),
        etapa: stageName(tenant, r.status),
        origem: r.source,
        imovel: r.property,
        chegou_em: r.created_at,
        ultima_movimentacao: r.moved_at,
        respondido: Boolean(r.first_response_at),
        tem_retorno_agendado: r.has_task,
      }));
    },

    async listar_imoveis(tenant, args) {
      const res = await db.query(
        `SELECT title, purpose, property_type, status, price, neighborhood, city, bedrooms, parking_spots, area_m2, updated_at
           FROM ig_properties
          WHERE tenant_id = $1 AND ($2::text IS NULL OR purpose = $2) AND ($3::text IS NULL OR status = $3)
            AND ($4::text IS NULL OR neighborhood ILIKE '%' || $4 || '%')
          ORDER BY updated_at DESC LIMIT 100`,
        [tenant.id, args.finalidade || null, args.status || null, args.bairro || null],
      );
      return res.rows;
    },

    async agenda(tenant, args) {
      const res = await db.query(
        `SELECT k.kind, k.title, k.due_at, l.name, m.name AS broker
           FROM ig_tasks k
           LEFT JOIN ig_leads l ON l.id = k.lead_id AND l.tenant_id = k.tenant_id
           LEFT JOIN ig_members m ON m.user_id = k.assigned_to AND m.tenant_id = k.tenant_id
          WHERE k.tenant_id = $1 AND k.done_at IS NULL AND k.due_at <= NOW() + make_interval(days => $2)
          ORDER BY k.due_at LIMIT 100`,
        [tenant.id, clamp(args.dias, 7, 90)],
      );
      // O título é texto livre e pode citar telefone: números longos são mascarados.
      return res.rows.map((r) => ({
        tipo: r.kind === 'visit' ? 'visita' : 'retorno',
        titulo: String(r.title || '').replace(/\+?\d[\d\s().-]{7,}\d/g, '[número oculto]'),
        quando: r.due_at,
        cliente: r.name ? firstName(r.name) : null,
        corretor: r.broker,
      }));
    },

    async propostas_pendentes(tenant) {
      const res = await db.query(
        `SELECT o.kind, o.amount, o.valid_until, o.created_at, l.name, p.title AS property
           FROM ig_proposals o
           JOIN ig_leads l ON l.id = o.lead_id AND l.tenant_id = o.tenant_id
           LEFT JOIN ig_properties p ON p.id = o.property_id AND p.tenant_id = o.tenant_id
          WHERE o.tenant_id = $1 AND o.status = 'pending' ORDER BY o.created_at DESC LIMIT 50`,
        [tenant.id],
      );
      return res.rows.map(({ name, ...r }) => ({ ...r, cliente: firstName(name) }));
    },
  };

  async function callTool(tenant, name, args = {}) {
    if (!Object.hasOwn(handlers, name)) throw imobError('Ferramenta desconhecida.', 404);
    return handlers[name](tenant, args);
  }

  /** Uma requisição HTTP do MCP, sem sessão: servidor e transporte nascem e morrem com ela. */
  async function handleMcp(req, res, token) {
    const tenant = await tenantByToken(token);
    if (!tenant) return res.status(404).json({ error: 'Endereço inválido.' });
    const server = new Server({ name: 'imobgrowth', version: '1.0.0' }, { capabilities: { tools: {} } });
    server.setRequestHandler(ListToolsRequestSchema, async () => ({
      tools: TOOLS.map((t) => ({ ...t, annotations: { readOnlyHint: true } })),
    }));
    server.setRequestHandler(CallToolRequestSchema, async ({ params }) => {
      try {
        const data = await callTool(tenant, params.name, params.arguments);
        return { content: [{ type: 'text', text: JSON.stringify(data) }] };
      } catch (err) {
        console.error(`[ImobGrowth] MCP ${params.name}:`, err.message);
        return { isError: true, content: [{ type: 'text', text: 'Não foi possível consultar agora.' }] };
      }
    });
    const transport = new StreamableHTTPServerTransport({ sessionIdGenerator: undefined, enableJsonResponse: true });
    res.on('close', () => {
      transport.close();
      server.close();
    });
    await server.connect(transport);
    await transport.handleRequest(req, res, req.body);
  }

  return {
    queries: { 'imob:getMcp': getMcp },
    mutations: { 'imob:createMcpToken': createMcpToken, 'imob:revokeMcpToken': revokeMcpToken },
    callTool,
    handleMcp,
  };
}
