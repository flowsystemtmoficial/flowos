import {createSocialAccountsService} from '../business/social-accounts.js';
import {createInstagramProfileService} from '../business/instagram-profile.js';
import { readFile } from 'node:fs/promises';
import { alinhamentoPool } from '../db_alinhamento.js';
import { requireOwner } from './alinhamento_routes.js';
import { createBusinessService } from '../business/service.js';
import { businessError } from '../business/catalog.js';
import {infrastructureDataQueries,infrastructureDataMutations} from './infrastructure_data_routes.js';
import {businessDataProjection} from '../infrastructure/data/runtime.js';
import {createCompanyService} from '../business/company-service.js';
import {createOpportunityService} from '../business/opportunity-service.js';
import {createMarketService} from '../business/market-service.js';
import {createSystemWorkspaceService,SYSTEM_WORKSPACES} from '../business/system-workspace.js';
import {createAgentInsightsService} from '../business/agent-insights.js';
import {createLeadService} from '../business/lead-service.js';
import {createContentService} from '../business/content-service.js';
import {buildBuMetrics,buildBuOverview} from '../business/bu-metrics.js';
import {createBuTargetsService} from '../business/bu-targets.js';
import {recordAndListHistory} from '../business/bu-history.js';
import {createBuOdisseiaService} from '../business/bu-odisseia.js';
import {buildOdisseiaContexto} from '../business/odisseia-contexto.js';
import {createTeamService} from '../business/team.js';
import {createCapitalService} from '../business/capital.js';
import {createRegionService} from '../business/region.js';
import {createSalesFunnelService} from '../business/sales-funnels.js';
import {createDailyOutreachService} from '../business/daily-outreach.js';
import {createInfraClientsService,listarClientes,lerCorrecoes} from '../business/infra-clients.js';
import {APP_OPERATION} from '../mentor/infra-context.js';
import {autoPool} from '../db_auto.js';
import {createAppProfileService} from '../business/app-profile.js';
import {pool} from '../db.js';
import {grillPool} from '../db_grill.js';
import {fitflowPool} from '../db_fitflow.js';
import {communicationsPool} from '../communications/database.js';
import {gemini} from '../ai/gemini.js';
import {sanitizarFluxos} from '../ai/tri_router.js';

const socialAccounts=createSocialAccountsService(alinhamentoPool);
const socialHandler=operation=>async(req,args={})=>socialAccounts[operation](await requireOwner(req),args);
const instagramProfile=createInstagramProfileService(alinhamentoPool);
const instagramHandler=operation=>async(req,args={})=>instagramProfile[operation](await requireOwner(req),args);
const service = createBusinessService(alinhamentoPool,{dataSourcesForOwner:businessDataProjection});
const company=createCompanyService(alinhamentoPool);
const opportunities=createOpportunityService(alinhamentoPool);
const markets=createMarketService(alinhamentoPool);
const systemWorkspace=createSystemWorkspaceService(alinhamentoPool);
const buTargets=createBuTargetsService(alinhamentoPool);
const buOdisseia=createBuOdisseiaService(alinhamentoPool);
const team=createTeamService(alinhamentoPool);
const capital=createCapitalService(alinhamentoPool);
const region=createRegionService(alinhamentoPool);
const funnels=createSalesFunnelService(alinhamentoPool);
const outreach=createDailyOutreachService(alinhamentoPool);
const infraClients=createInfraClientsService(alinhamentoPool);
const appProfiles=createAppProfileService(alinhamentoPool);
const buPools=()=>({alinhamento:alinhamentoPool,guardian:pool,grillflow:grillPool,fitflow:fitflowPool,autoflow:autoPool});
const leads=createLeadService(alinhamentoPool);
const contents=createContentService(alinhamentoPool);
const agentInsights=createAgentInsightsService({alignmentDb:alinhamentoPool,communicationsDb:communicationsPool});
let schema;
const ready = () => {
  schema ??= readFile(new URL('../../scripts/migrations/triforce_business.sql', import.meta.url), 'utf8')
    .then((sql) => alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_growth.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_company_map.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_opportunities.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_markets.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_offer_profile.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_offer_market.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_company_map_market.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_leads.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_offer_sentence.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_finance_settings.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_infra_primary_kpi.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_company_map_lead.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_offer_infrastructure.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_leads_connections.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_contents.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_module_bank.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_connection_layer.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_bu_targets.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_bu_odisseia.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_persona_outreach.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_manuals.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_team.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_capital.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_app_profiles.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_region.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_infra_clients.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_sales_funnels.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_daily_outreach.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>readFile(new URL('../../scripts/migrations/business_mrr_snapshots.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql))
    .then(()=>alinhamentoPool.query(`
      CREATE TABLE IF NOT EXISTS aln_business_products (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        nome VARCHAR(255) NOT NULL,
        categoria VARCHAR(100) NOT NULL DEFAULT 'Chatbot / Automação',
        modelo_cobranca VARCHAR(40) NOT NULL DEFAULT 'recorrente',
        preco NUMERIC(14,2) NOT NULL DEFAULT 0,
        setup_fee NUMERIC(14,2) NOT NULL DEFAULT 0,
        custo_entrega NUMERIC(14,2) NOT NULL DEFAULT 0,
        publico_alvo VARCHAR(255),
        link_vendas TEXT,
        entregaveis TEXT,
        status VARCHAR(30) NOT NULL DEFAULT 'ativo',
        market_id UUID,
        market_name VARCHAR(255),
        niche_id VARCHAR(120),
        niche_name VARCHAR(255),
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      ALTER TABLE aln_business_products
        ADD COLUMN IF NOT EXISTS market_id UUID,
        ADD COLUMN IF NOT EXISTS market_name VARCHAR(255),
        ADD COLUMN IF NOT EXISTS niche_id VARCHAR(120),
        ADD COLUMN IF NOT EXISTS niche_name VARCHAR(255),
        ADD COLUMN IF NOT EXISTS supplier_id TEXT,
        ADD COLUMN IF NOT EXISTS supplier_name VARCHAR(255),
        ADD COLUMN IF NOT EXISTS supplier_items JSONB NOT NULL DEFAULT '[]'::jsonb;
      CREATE INDEX IF NOT EXISTS idx_aln_business_products_owner ON aln_business_products(owner_email, status, updated_at DESC);

      CREATE TABLE IF NOT EXISTS aln_operacao_domains (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        domain VARCHAR(255) NOT NULL,
        registrar VARCHAR(120),
        dns_provider VARCHAR(120),
        hosting VARCHAR(120),
        ssl_active BOOLEAN NOT NULL DEFAULT TRUE,
        expires_at DATE,
        annual_cost NUMERIC(12,2) NOT NULL DEFAULT 0,
        linked_project VARCHAR(160),
        status VARCHAR(30) NOT NULL DEFAULT 'ativo',
        notes TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_operacao_domains_owner ON aln_operacao_domains(owner_email, status, expires_at);

      CREATE TABLE IF NOT EXISTS aln_iptv_paineis (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        nome VARCHAR(160) NOT NULL,
        url_painel TEXT,
        usuario_revenda VARCHAR(120),
        creditos_disponiveis INTEGER NOT NULL DEFAULT 0,
        custo_credito NUMERIC(10,2) NOT NULL DEFAULT 0,
        status VARCHAR(30) NOT NULL DEFAULT 'ativo',
        observacoes TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_iptv_paineis_owner ON aln_iptv_paineis(owner_email);

      CREATE TABLE IF NOT EXISTS aln_iptv_planos (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        nome VARCHAR(160) NOT NULL,
        duracao_meses INTEGER NOT NULL DEFAULT 1,
        telas INTEGER NOT NULL DEFAULT 1,
        preco NUMERIC(12,2) NOT NULL DEFAULT 0,
        custo_creditos INTEGER NOT NULL DEFAULT 1,
        custo_reais NUMERIC(12,2) NOT NULL DEFAULT 0,
        ativo BOOLEAN NOT NULL DEFAULT TRUE,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      CREATE INDEX IF NOT EXISTS idx_aln_iptv_planos_owner ON aln_iptv_planos(owner_email);

      CREATE TABLE IF NOT EXISTS aln_iptv_clientes (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        owner_email VARCHAR(255) NOT NULL,
        nome VARCHAR(200) NOT NULL,
        whatsapp VARCHAR(60),
        usuario_painel VARCHAR(160),
        senha_painel VARCHAR(160),
        app_dispositivo VARCHAR(100) NOT NULL DEFAULT 'IPTV Smarters',
        plano_nome VARCHAR(120) NOT NULL DEFAULT 'Mensal',
        telas INTEGER NOT NULL DEFAULT 1,
        valor_mensal NUMERIC(12,2) NOT NULL DEFAULT 0,
        custo_creditos INTEGER NOT NULL DEFAULT 1,
        painel_id UUID REFERENCES aln_iptv_paineis(id) ON DELETE SET NULL,
        data_vencimento DATE NOT NULL DEFAULT (CURRENT_DATE + INTERVAL '30 days')::date,
        status VARCHAR(30) NOT NULL DEFAULT 'ativo',
        observacoes TEXT,
        created_at TIMESTAMPTZ DEFAULT NOW(),
        updated_at TIMESTAMPTZ DEFAULT NOW()
      );
      ALTER TABLE aln_iptv_clientes ADD COLUMN IF NOT EXISTS senha_painel VARCHAR(160);
      CREATE INDEX IF NOT EXISTS idx_aln_iptv_clientes_owner ON aln_iptv_clientes(owner_email, data_vencimento);
    `))
    .then(()=>readFile(new URL('../../scripts/migrations/business_system_workspace.sql',import.meta.url),'utf8'))
    .then(sql=>alinhamentoPool.query(sql)).catch((error) => { schema = null; throw error; });
  return schema;
};
const handler = (operation) => async (req, args = {}) => {
  const owner = await requireOwner(req);
  await ready();
  return service[operation](owner, args);
};
const companyHandler=operation=>async(req,args={})=>{const owner=await requireOwner(req);await ready();return company[operation](owner,args);};
const opportunityHandler=operation=>async(req,args={})=>{const owner=await requireOwner(req);await ready();return opportunities[operation](owner,args);};
const marketHandler=operation=>async(req,args={})=>{const owner=await requireOwner(req);await ready();return markets[operation](owner,args);};
const systemWorkspaceHandler=operation=>async(req)=>{const owner=await requireOwner(req);await ready();return systemWorkspace[operation](owner);};
const leadHandler=operation=>async(req,args={})=>{const owner=await requireOwner(req);await ready();return leads[operation](owner,args);};
const contentHandler=operation=>async(req,args={})=>{const owner=await requireOwner(req);await ready();return contents[operation](owner,args);};
const agentInsightsHandler=async(req)=>{const owner=await requireOwner(req);await ready();return agentInsights.list(owner);};
const triRouterUso=new Map();
// Limite diário por usuário (proteção de custo). Padrão 60 pedidos/dia.
const triRouterLimiteOk=(owner)=>{
  const limite=Number(process.env.TRI_ROUTER_DAILY_LIMIT)||60;
  const dia=new Date().toISOString().slice(0,10);
  const atual=triRouterUso.get(owner);
  const uso=atual&&atual.dia===dia?atual:{dia,n:0};
  if(uso.n>=limite){triRouterUso.set(owner,uso);return false;}
  uso.n+=1;triRouterUso.set(owner,uso);
  if(triRouterUso.size>5000)for(const [k,v] of triRouterUso)if(v.dia!==dia)triRouterUso.delete(k);
  return true;
};
const triRouter=async(req,args={})=>{
  const owner=await requireOwner(req);
  if(process.env.TRI_ROUTER_ENABLED!=='true')return {enabled:false,message:'O roteador de IA do TRI está desativado.'};
  const message=String(args.message||'').trim().slice(0,1200);
  const flows=sanitizarFluxos(args.flows);
  if(!message||!flows.length)return {enabled:true,flow:'',preset:{},message:'Não encontrei um fluxo disponível para esse pedido.'};
  if(!triRouterLimiteOk(owner))return {enabled:true,flow:'',preset:{},limited:true,message:'Você atingiu o limite diário de pedidos em texto livre. Use as opções do menu.'};
  const routed=await gemini.routeTri(message,flows,args.context);
  return {enabled:true,...routed};
};
export const alinhamentoBusinessQueries = {
  ...infrastructureDataQueries,
  'alinhamento:listSocialAccounts':socialHandler('list'),
  'alinhamento:getInstagramProfile':instagramHandler('get'),
  'alinhamento:getWhatsappConfig':socialHandler('getWhatsappConfig'),
  'alinhamento:listBusiness': handler('list'),
  'alinhamento:getBuMetrics':async(req,args={})=>{
    const owner=await requireOwner(req);await ready();
    const key=String(args.key||'');
    await systemWorkspace.ensureWorkspace(owner,key); // valida a chave e garante a infra
    const metrics=await buildBuMetrics(buPools(),owner,key);
    // O histórico é complemento: se falhar, a tela abre sem ele.
    const historico=await recordAndListHistory(alinhamentoPool,owner,key,metrics).catch(()=>[]);
    return {...metrics,historico};
  },
  'alinhamento:getBuOdisseia':async(req,args={})=>{const owner=await requireOwner(req);await ready();return buOdisseia.get(owner,args);},
  'alinhamento:getOdisseiaContexto':async(req,args={})=>{const owner=await requireOwner(req);await ready();return buildOdisseiaContexto(buPools(),owner,args);},
  'alinhamento:getAppPerfil':async(req,args={})=>{const owner=await requireOwner(req);await ready();return appProfiles.get(owner,args);},
  'alinhamento:getCapital':async(req)=>{const owner=await requireOwner(req);await ready();return capital.get(owner);},
  'alinhamento:getRegiao':async(req)=>{const owner=await requireOwner(req);await ready();return region.get(owner);},
  'alinhamento:listAbordagens':async(req)=>{const owner=await requireOwner(req);await ready();return outreach.list(owner);},
  'alinhamento:listFunis':async(req)=>{const owner=await requireOwner(req);await ready();return funnels.list(owner);},
  'alinhamento:getEquipe':async(req)=>{const owner=await requireOwner(req);await ready();return team.get(owner);},
  // Empresa › Infraestruturas: estágio, apps e clientes de cada infra (as do sistema e as criadas à mão).
  'alinhamento:getInfraestruturas':async(req)=>{
    const owner=await requireOwner(req);await ready();
    for(const key of Object.keys(SYSTEM_WORKSPACES))await systemWorkspace.ensureWorkspace(owner,key);
    const pools=buPools();
    const [infras,perfis]=await Promise.all([
      alinhamentoPool.query('SELECT id,name,system_key,stage,responsible FROM aln_business_infrastructures WHERE owner_email=$1 ORDER BY created_at,id',[owner]).then(r=>r.rows),
      appProfiles.list(owner),
    ]);
    return Promise.all(infras.map(async i=>{
      const key=i.system_key&&SYSTEM_WORKSPACES[i.system_key]?i.system_key:'';
      const base={id:i.id,key,nome:i.name,estagio:i.stage||'ideia',responsavel:i.responsible||''};
      if(!key)return {...base,apps:[],clientes:[],kpis:null};
      const operacao=APP_OPERATION[key]?await APP_OPERATION[key](pools).catch(()=>null):null;
      const [metricas,correcoes]=await Promise.all([
        buildBuMetrics(pools,owner,key,new Date(),{operacao}),
        lerCorrecoes(alinhamentoPool,owner,key),
      ]);
      return {...base,
        apps:SYSTEM_WORKSPACES[key].products.map(app=>({app,status:perfis.find(p=>p.bu_key===key&&p.app===app)?.dados?.status||''})),
        clientes:listarClientes(key,operacao,correcoes)||[],
        kpis:metricas.kpis};
    }));
  },
  'alinhamento:getBuOverview':async(req)=>{
    const owner=await requireOwner(req);await ready();
    for(const key of Object.keys(SYSTEM_WORKSPACES))await systemWorkspace.ensureWorkspace(owner,key);
    const [overview,share]=await Promise.all([
      buildBuOverview(buPools(),owner),
      alinhamentoPool.query('SELECT owner_share_pct::float8 AS pct FROM aln_business_finance_settings WHERE owner_email=$1',[owner]),
    ]);
    return {...overview,ownerSharePct:share.rows[0]?.pct??0};
  },
  'alinhamento:getCompanyMap':companyHandler('get'),
  'alinhamento:getOpportunityMatrix':opportunityHandler('get'),
  'alinhamento:listBusinessMarkets':marketHandler('list'),
  'alinhamento:listBusinessLeads':leadHandler('list'),
  'alinhamento:getBusinessLead':leadHandler('get'),
  'alinhamento:listBusinessContents':contentHandler('list'),
  'alinhamento:getBusinessContent':contentHandler('get'),
  'alinhamento:agentInsights':agentInsightsHandler,
  'alinhamento:getFinanceSettings':handler('getFinanceSettings'),
  'alinhamento:listBusinessProducts': async (req) => {
    const owner = await requireOwner(req);
    await ready();
    const res = await alinhamentoPool.query(
      `SELECT id, nome, categoria,
              modelo_cobranca AS "modeloCobranca",
              preco::float8 AS preco,
              setup_fee::float8 AS "setupFee",
              custo_entrega::float8 AS "custoEntrega",
              publico_alvo AS "publicoAlvo",
              link_vendas AS "linkVendas",
              entregaveis, status,
              market_id AS "marketId",
              market_name AS "marketName",
              niche_id AS "nicheId",
              niche_name AS "nicheName",
              supplier_id AS "supplierId",
              supplier_name AS "supplierName",
              COALESCE(supplier_items, '[]'::jsonb) AS "supplierItems",
              created_at AS "createdAt",
              updated_at AS "updatedAt"
         FROM aln_business_products
        WHERE owner_email = $1
        ORDER BY CASE status WHEN 'ativo' THEN 0 WHEN 'validando' THEN 1 WHEN 'em_desenvolvimento' THEN 2 WHEN 'ideia' THEN 3 WHEN 'rascunho' THEN 4 ELSE 5 END, updated_at DESC`,
      [owner]
    );
    const produtos = res.rows;
    const ativos = produtos.filter((p) => p.status === 'ativo');
    const ticketMedio = ativos.length
      ? ativos.reduce((s, p) => s + (Number(p.preco) || 0), 0) / ativos.length
      : 0;
    const setupMedio = ativos.length
      ? ativos.reduce((s, p) => s + (Number(p.setupFee) || 0), 0) / ativos.length
      : 0;
    return {
      produtos,
      resumo: {
        total: produtos.length,
        ativos: ativos.length,
        ticketMedio: Math.round(ticketMedio * 100) / 100,
        setupMedio: Math.round(setupMedio * 100) / 100,
      },
    };
  },
  'alinhamento:getIptvDashboard': async (req) => {
    const owner = await requireOwner(req);
    await ready();
    const [paineisRes, planosRes, clientesRes] = await Promise.all([
      alinhamentoPool.query(
        `SELECT id, nome, url_painel AS "urlPainel", usuario_revenda AS "usuarioRevenda",
                creditos_disponiveis AS "creditosDisponiveis",
                custo_credito::float8 AS "custoCredito",
                status, observacoes
           FROM aln_iptv_paineis
          WHERE owner_email = $1
          ORDER BY CASE status WHEN 'ativo' THEN 0 ELSE 1 END, nome`,
        [owner]
      ),
      alinhamentoPool.query(
        `SELECT id, nome, duracao_meses AS "duracaoMeses", telas,
                preco::float8 AS preco, custo_creditos AS "custoCreditos",
                custo_reais::float8 AS "custoReais", ativo
           FROM aln_iptv_planos
          WHERE owner_email = $1
          ORDER BY duracao_meses, telas, preco`,
        [owner]
      ),
      alinhamentoPool.query(
        `SELECT c.id, c.nome, c.whatsapp, c.usuario_painel AS "usuarioPainel",
                c.senha_painel AS "senhaPainel",
                c.app_dispositivo AS "appDispositivo", c.plano_nome AS "planoNome",
                c.telas, c.valor_mensal::float8 AS "valorMensal",
                c.custo_creditos AS "custoCreditos", c.painel_id AS "painelId",
                p.nome AS "painelNome",
                c.data_vencimento::text AS "dataVencimento",
                (c.data_vencimento - CURRENT_DATE)::int AS "diasParaVencer",
                c.status, c.observacoes
           FROM aln_iptv_clientes c
           LEFT JOIN aln_iptv_paineis p ON p.id = c.painel_id
          WHERE c.owner_email = $1
          ORDER BY c.data_vencimento ASC, c.nome ASC`,
        [owner]
      ),
    ]);
    const paineis = paineisRes.rows;
    const planos = planosRes.rows;
    const clientes = clientesRes.rows;
    const painelCustoMap = Object.fromEntries(paineis.map((p) => [p.id, Number(p.custoCredito) || 0]));
    const ativos = clientes.filter((c) => c.status === 'ativo');
    const mrr = ativos.reduce((s, c) => s + (Number(c.valorMensal) || 0), 0);
    const custoEstimado = ativos.reduce((s, c) => {
      const unit = c.painelId ? (painelCustoMap[c.painelId] || 0) : 0;
      return s + unit * (Number(c.custoCreditos) || 1);
    }, 0);
    const vencendo7d = ativos.filter((c) => c.diasParaVencer >= 0 && c.diasParaVencer <= 7).length;
    const vencidos = ativos.filter((c) => c.diasParaVencer < 0).length;
    const testes = clientes.filter((c) => c.status === 'teste').length;
    const totalCreditos = paineis.reduce((s, p) => s + (Number(p.creditosDisponiveis) || 0), 0);

    return {
      paineis,
      planos,
      clientes,
      resumo: {
        totalClientes: clientes.length,
        ativos: ativos.length,
        vencendo7d,
        vencidos,
        testes,
        mrr: Math.round(mrr * 100) / 100,
        custoEstimado: Math.round(custoEstimado * 100) / 100,
        lucroEstimado: Math.round((mrr - custoEstimado) * 100) / 100,
        totalCreditos,
      },
    };
  },
  'operacao:listDomains': async (req) => {
    const owner = await requireOwner(req);
    await ready();
    const res = await alinhamentoPool.query(
      `SELECT id, domain, registrar, dns_provider AS "dnsProvider", hosting,
              ssl_active AS "sslActive", expires_at::text AS "expiresAt",
              annual_cost::float8 AS "annualCost", linked_project AS "linkedProject",
              status, notes, created_at AS "createdAt", updated_at AS "updatedAt"
         FROM aln_operacao_domains
        WHERE owner_email = $1
        ORDER BY CASE status WHEN 'ativo' THEN 0 WHEN 'expirando' THEN 1 ELSE 2 END, expires_at ASC NULLS LAST, domain ASC`,
      [owner]
    );
    return res.rows;
  },
};
export const alinhamentoBusinessMutations = {
  ...infrastructureDataMutations,
  'alinhamento:saveSocialAccount':socialHandler('save'),
  'alinhamento:saveInstagramStrategy':instagramHandler('saveStrategy'),
  'alinhamento:saveInstagramProfile':instagramHandler('saveProfile'),
  'alinhamento:removeSocialAccount':socialHandler('remove'),
  'alinhamento:saveWhatsappConfig':socialHandler('saveWhatsappConfig'),
  'alinhamento:saveFinanceSettings':handler('saveFinanceSettings'),
  // Grava só o percentual: saveFinanceSettings sobrescreveria pró-labore e impostos com os padrões.
  'alinhamento:saveOwnerShare':async(req,args={})=>{
    const owner=await requireOwner(req);await ready();
    const pct=Number(args.pct);
    if(args.pct===null||args.pct===''||!Number.isFinite(pct)||pct<0||pct>100)throw businessError('Informe um percentual entre 0 e 100.');
    await alinhamentoPool.query(`INSERT INTO aln_business_finance_settings (owner_email,owner_share_pct) VALUES ($1,$2)
      ON CONFLICT (owner_email) DO UPDATE SET owner_share_pct=EXCLUDED.owner_share_pct,updated_at=NOW()`,[owner,pct]);
    return {ownerSharePct:pct};
  },
  'alinhamento:saveBusinessMarket':marketHandler('save'),
  'alinhamento:linkBusinessMarket':marketHandler('link'),
  'alinhamento:removeBusinessMarket':marketHandler('remove'),
  'alinhamento:ensureImobGrowthWorkspace':systemWorkspaceHandler('ensureImobGrowth'),
  'alinhamento:ensureInfraWorkspace':async(req,args={})=>{const owner=await requireOwner(req);await ready();return systemWorkspace.ensureWorkspace(owner,String(args.key||''));},
  'alinhamento:saveAppPerfil':async(req,args={})=>{const owner=await requireOwner(req);await ready();return appProfiles.save(owner,args);},
  'alinhamento:saveCapital':async(req,args={})=>{const owner=await requireOwner(req);await ready();return capital.save(owner,args);},
  'alinhamento:saveInfraCliente':async(req,args={})=>{const owner=await requireOwner(req);await ready();return infraClients.save(owner,args);},
  'alinhamento:saveRegiao':async(req,args={})=>{const owner=await requireOwner(req);await ready();return region.save(owner,args);},
  'alinhamento:addAbordagem':async(req,args={})=>{const owner=await requireOwner(req);await ready();return outreach.add(owner,args);},
  'alinhamento:saveFunil':async(req,args={})=>{const owner=await requireOwner(req);await ready();return funnels.save(owner,args);},
  'alinhamento:deleteFunil':async(req,args={})=>{const owner=await requireOwner(req);await ready();return funnels.remove(owner,args);},
  'alinhamento:saveEquipe':async(req,args={})=>{const owner=await requireOwner(req);await ready();return team.save(owner,args);},
  'alinhamento:importBuOdisseia':async(req,args={})=>{const owner=await requireOwner(req);await ready();return buOdisseia.importar(owner,args);},
  'alinhamento:saveBuOdisseia':async(req,args={})=>{const owner=await requireOwner(req);await ready();return buOdisseia.save(owner,args);},
  'alinhamento:saveBuTarget':async(req,args={})=>{const owner=await requireOwner(req);await ready();return buTargets.saveTarget(owner,String(args.key||''),args);},
  'alinhamento:removeBuTarget':async(req,args={})=>{const owner=await requireOwner(req);await ready();return buTargets.removeTarget(owner,String(args.key||''),args.id);},
  'alinhamento:saveBuProfile':async(req,args={})=>{const owner=await requireOwner(req);await ready();return buTargets.saveProfile(owner,String(args.key||''),args);},
  'alinhamento:saveBusinessLead':leadHandler('save'),
  'alinhamento:removeBusinessLead':leadHandler('remove'),
  'alinhamento:saveBusinessContent':contentHandler('save'),
  'alinhamento:removeBusinessContent':contentHandler('remove'),
  'alinhamento:saveOpportunity':opportunityHandler('save'),
  'alinhamento:importCompanyOpportunities':opportunityHandler('importProcesses'),
  'alinhamento:saveCompanyProfile':companyHandler('saveProfile'),
  'alinhamento:saveCompanyProcess':companyHandler('saveProcess'),
  'alinhamento:saveBusiness': handler('save'),
  'alinhamento:saveBusinessInfraLayer': handler('saveInfrastructureLayer'),
  'alinhamento:removeBusiness': handler('remove'),
  'alinhamento:startBusiness': handler('start'),
  'alinhamento:cloneBusiness': handler('clone'),
  'alinhamento:saveBusinessClient': handler('saveClient'),
  'alinhamento:saveBusinessJourney': handler('saveJourney'),
  'alinhamento:createBusinessProposal': handler('createProposal'),
  'alinhamento:acceptBusinessProposal': handler('acceptProposal'),
  'alinhamento:saveBusinessResult': handler('saveResult'),
  'alinhamento:saveBusinessFinance': handler('saveFinance'),
  'alinhamento:linkBusinessSystem': handler('linkSystem'),
  'alinhamento:saveBusinessProduct': async (req, args = {}) => {
    const owner = await requireOwner(req);
    await ready();
    const nome = String(args.nome || '').trim();
    if (!nome) throw new Error('Nome do produto é obrigatório.');
    const categoria = String(args.categoria || 'Chatbot / Automação').trim();
    const modeloCobranca = ['recorrente', 'unico', 'hibrido'].includes(args.modeloCobranca)
      ? args.modeloCobranca
      : 'recorrente';
    const preco = Number(args.preco) || 0;
    const setupFee = Number(args.setupFee) || 0;
    const custoEntrega = Number(args.custoEntrega) || 0;
    const publicoAlvo = args.publicoAlvo ? String(args.publicoAlvo).trim() : null;
    const linkVendas = args.linkVendas ? String(args.linkVendas).trim() : null;
    const entregaveis = args.entregaveis ? String(args.entregaveis).trim() : null;
    const status = ['ativo', 'ideia', 'validando', 'em_desenvolvimento', 'rascunho', 'pausado'].includes(args.status) ? args.status : 'ativo';
    const marketId = args.marketId ? String(args.marketId).trim() : null;
    const marketName = args.marketName ? String(args.marketName).trim() : null;
    const nicheId = args.nicheId ? String(args.nicheId).trim() : null;
    const nicheName = args.nicheName ? String(args.nicheName).trim() : null;
    const supplierId = args.supplierId ? String(args.supplierId).trim() : null;
    const supplierName = args.supplierName ? String(args.supplierName).trim() : null;
    const supplierItems = Array.isArray(args.supplierItems) ? args.supplierItems : [];
    const cols = `id, nome, categoria, modelo_cobranca AS "modeloCobranca",
      preco::float8 AS preco, setup_fee::float8 AS "setupFee", custo_entrega::float8 AS "custoEntrega",
      publico_alvo AS "publicoAlvo", link_vendas AS "linkVendas", entregaveis, status,
      market_id AS "marketId", market_name AS "marketName", niche_id AS "nicheId", niche_name AS "nicheName",
      supplier_id AS "supplierId", supplier_name AS "supplierName", COALESCE(supplier_items, '[]'::jsonb) AS "supplierItems",
      created_at AS "createdAt", updated_at AS "updatedAt"`;
    if (args.id) {
      const res = await alinhamentoPool.query(
        `UPDATE aln_business_products
            SET nome = $1, categoria = $2, modelo_cobranca = $3, preco = $4, setup_fee = $5,
                custo_entrega = $6, publico_alvo = $7, link_vendas = $8, entregaveis = $9,
                status = $10, market_id = $11, market_name = $12, niche_id = $13, niche_name = $14,
                supplier_id = $15, supplier_name = $16, supplier_items = $17::jsonb,
                updated_at = NOW()
          WHERE id = $18 AND owner_email = $19
          RETURNING ${cols}`,
        [nome, categoria, modeloCobranca, preco, setupFee, custoEntrega, publicoAlvo, linkVendas, entregaveis, status, marketId, marketName, nicheId, nicheName, supplierId, supplierName, JSON.stringify(supplierItems), args.id, owner]
      );
      if (!res.rows[0]) throw new Error('Produto não encontrado.');
      return res.rows[0];
    }
    const res = await alinhamentoPool.query(
      `INSERT INTO aln_business_products
         (owner_email, nome, categoria, modelo_cobranca, preco, setup_fee, custo_entrega, publico_alvo, link_vendas, entregaveis, status, market_id, market_name, niche_id, niche_name, supplier_id, supplier_name, supplier_items)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18::jsonb)
       RETURNING ${cols}`,
      [owner, nome, categoria, modeloCobranca, preco, setupFee, custoEntrega, publicoAlvo, linkVendas, entregaveis, status, marketId, marketName, nicheId, nicheName, supplierId, supplierName, JSON.stringify(supplierItems)]
    );
    return res.rows[0];
  },
  'alinhamento:deleteBusinessProduct': async (req, args = {}) => {
    const owner = await requireOwner(req);
    await ready();
    if (!args.id) throw new Error('ID do produto não informado.');
    const res = await alinhamentoPool.query(
      'DELETE FROM aln_business_products WHERE id = $1 AND owner_email = $2 RETURNING id',
      [args.id, owner]
    );
    if (!res.rows[0]) throw new Error('Produto não encontrado.');
    return { success: true };
  },
  'alinhamento:saveIptvPainel': async (req, args = {}) => {
    const owner = await requireOwner(req);
    await ready();
    const nome = String(args.nome || '').trim();
    if (!nome) throw new Error('Nome do painel é obrigatório.');
    const urlPainel = args.urlPainel ? String(args.urlPainel).trim() : null;
    const usuarioRevenda = args.usuarioRevenda ? String(args.usuarioRevenda).trim() : null;
    const creditosDisponiveis = Math.max(0, Number(args.creditosDisponiveis) || 0);
    const custoCredito = Math.max(0, Number(args.custoCredito) || 0);
    const status = ['ativo', 'reserva', 'offline'].includes(args.status) ? args.status : 'ativo';
    const observacoes = args.observacoes ? String(args.observacoes).trim() : null;
    if (args.id) {
      const res = await alinhamentoPool.query(
        `UPDATE aln_iptv_paineis
            SET nome = $1, url_painel = $2, usuario_revenda = $3, creditos_disponiveis = $4,
                custo_credito = $5, status = $6, observacoes = $7, updated_at = NOW()
          WHERE id = $8 AND owner_email = $9
          RETURNING id`,
        [nome, urlPainel, usuarioRevenda, creditosDisponiveis, custoCredito, status, observacoes, args.id, owner]
      );
      if (!res.rows[0]) throw new Error('Painel não encontrado.');
      return res.rows[0];
    }
    const res = await alinhamentoPool.query(
      `INSERT INTO aln_iptv_paineis
         (owner_email, nome, url_painel, usuario_revenda, creditos_disponiveis, custo_credito, status, observacoes)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8)
       RETURNING id`,
      [owner, nome, urlPainel, usuarioRevenda, creditosDisponiveis, custoCredito, status, observacoes]
    );
    return res.rows[0];
  },
  'alinhamento:ajustarCreditosIptvPainel': async (req, args = {}) => {
    const owner = await requireOwner(req);
    await ready();
    const delta = Number(args.delta) || 0;
    const res = await alinhamentoPool.query(
      `UPDATE aln_iptv_paineis
          SET creditos_disponiveis = GREATEST(0, creditos_disponiveis + $1), updated_at = NOW()
        WHERE id = $2 AND owner_email = $3
        RETURNING id, creditos_disponiveis AS "creditosDisponiveis"`,
      [delta, args.id, owner]
    );
    if (!res.rows[0]) throw new Error('Painel não encontrado.');
    return res.rows[0];
  },
  'alinhamento:deleteIptvPainel': async (req, args = {}) => {
    const owner = await requireOwner(req);
    await ready();
    await alinhamentoPool.query('DELETE FROM aln_iptv_paineis WHERE id = $1 AND owner_email = $2', [args.id, owner]);
    return { success: true };
  },
  'alinhamento:saveIptvPlano': async (req, args = {}) => {
    const owner = await requireOwner(req);
    await ready();
    const nome = String(args.nome || '').trim();
    if (!nome) throw new Error('Nome do plano é obrigatório.');
    const duracaoMeses = Math.max(1, Number(args.duracaoMeses) || 1);
    const telas = Math.max(1, Number(args.telas) || 1);
    const preco = Math.max(0, Number(args.preco) || 0);
    const custoCreditos = Math.max(0, Number(args.custoCreditos) || 1);
    const custoReais = Math.max(0, Number(args.custoReais) || 0);
    const ativo = args.ativo !== false;
    if (args.id) {
      const res = await alinhamentoPool.query(
        `UPDATE aln_iptv_planos
            SET nome = $1, duracao_meses = $2, telas = $3, preco = $4,
                custo_creditos = $5, custo_reais = $6, ativo = $7, updated_at = NOW()
          WHERE id = $8 AND owner_email = $9
          RETURNING id`,
        [nome, duracaoMeses, telas, preco, custoCreditos, custoReais, ativo, args.id, owner]
      );
      if (!res.rows[0]) throw new Error('Plano não encontrado.');
      return res.rows[0];
    }
    const res = await alinhamentoPool.query(
      `INSERT INTO aln_iptv_planos
         (owner_email, nome, duracao_meses, telas, preco, custo_creditos, custo_reais, ativo)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8)
       RETURNING id`,
      [owner, nome, duracaoMeses, telas, preco, custoCreditos, custoReais, ativo]
    );
    return res.rows[0];
  },
  'alinhamento:deleteIptvPlano': async (req, args = {}) => {
    const owner = await requireOwner(req);
    await ready();
    await alinhamentoPool.query('DELETE FROM aln_iptv_planos WHERE id = $1 AND owner_email = $2', [args.id, owner]);
    return { success: true };
  },
  'alinhamento:saveIptvCliente': async (req, args = {}) => {
    const owner = await requireOwner(req);
    await ready();
    const nome = String(args.nome || '').trim();
    if (!nome) throw new Error('Nome do cliente é obrigatório.');
    const whatsapp = args.whatsapp ? String(args.whatsapp).trim() : null;
    const usuarioPainel = args.usuarioPainel ? String(args.usuarioPainel).trim() : null;
    const senhaPainel = args.senhaPainel ? String(args.senhaPainel).trim() : null;
    const appDispositivo = String(args.appDispositivo || 'IPTV Smarters').trim();
    const planoNome = String(args.planoNome || 'Mensal').trim();
    const telas = Math.max(1, Number(args.telas) || 1);
    const valorMensal = Math.max(0, Number(args.valorMensal) || 0);
    const custoCreditos = Math.max(0, Number(args.custoCreditos) || 1);
    const painelId = args.painelId ? String(args.painelId).trim() : null;
    const dataVencimento = String(args.dataVencimento || '').slice(0, 10) || new Date(Date.now() + 30 * 86400000).toISOString().slice(0, 10);
    const status = ['ativo', 'teste', 'cancelado'].includes(args.status) ? args.status : 'ativo';
    const observacoes = args.observacoes ? String(args.observacoes).trim() : null;
    if (args.id) {
      const res = await alinhamentoPool.query(
        `UPDATE aln_iptv_clientes
            SET nome = $1, whatsapp = $2, usuario_painel = $3, senha_painel = $4,
                app_dispositivo = $5, plano_nome = $6, telas = $7, valor_mensal = $8,
                custo_creditos = $9, painel_id = $10, data_vencimento = $11::date,
                status = $12, observacoes = $13, updated_at = NOW()
          WHERE id = $14 AND owner_email = $15
          RETURNING id`,
        [nome, whatsapp, usuarioPainel, senhaPainel, appDispositivo, planoNome, telas, valorMensal, custoCreditos, painelId || null, dataVencimento, status, observacoes, args.id, owner]
      );
      if (!res.rows[0]) throw new Error('Cliente não encontrado.');
      return res.rows[0];
    }
    const res = await alinhamentoPool.query(
      `INSERT INTO aln_iptv_clientes
         (owner_email, nome, whatsapp, usuario_painel, senha_painel, app_dispositivo, plano_nome, telas,
          valor_mensal, custo_creditos, painel_id, data_vencimento, status, observacoes)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12::date,$13,$14)
       RETURNING id`,
      [owner, nome, whatsapp, usuarioPainel, senhaPainel, appDispositivo, planoNome, telas, valorMensal, custoCreditos, painelId || null, dataVencimento, status, observacoes]
    );
    return res.rows[0];
  },
  'alinhamento:renovarIptvCliente': async (req, args = {}) => {
    const owner = await requireOwner(req);
    await ready();
    const meses = Math.max(1, Number(args.meses) || 1);
    const cur = await alinhamentoPool.query(
      'SELECT id, painel_id, custo_creditos, data_vencimento FROM aln_iptv_clientes WHERE id = $1 AND owner_email = $2',
      [args.id, owner]
    );
    if (!cur.rows[0]) throw new Error('Cliente não encontrado.');
    const row = cur.rows[0];
    await alinhamentoPool.query(
      `UPDATE aln_iptv_clientes
          SET status = 'ativo',
              data_vencimento = (GREATEST(data_vencimento, CURRENT_DATE) + ($1 * INTERVAL '1 month'))::date,
              updated_at = NOW()
        WHERE id = $2 AND owner_email = $3`,
      [meses, args.id, owner]
    );
    if (args.descontarCreditos !== false && row.painel_id) {
      const creditos = (Number(row.custo_creditos) || 1) * meses;
      await alinhamentoPool.query(
        `UPDATE aln_iptv_paineis
            SET creditos_disponiveis = GREATEST(0, creditos_disponiveis - $1), updated_at = NOW()
          WHERE id = $2 AND owner_email = $3`,
        [creditos, row.painel_id, owner]
      );
    }
    return { success: true };
  },
  'alinhamento:deleteIptvCliente': async (req, args = {}) => {
    const owner = await requireOwner(req);
    await ready();
    await alinhamentoPool.query('DELETE FROM aln_iptv_clientes WHERE id = $1 AND owner_email = $2', [args.id, owner]);
    return { success: true };
  },
  'operacao:saveDomain': async (req, args = {}) => {
    const owner = await requireOwner(req);
    await ready();
    const domain = String(args.domain || '').trim().toLowerCase();
    if (!domain) throw new Error('Informe o domínio.');
    const registrar = args.registrar ? String(args.registrar).trim() : null;
    const dnsProvider = args.dnsProvider ? String(args.dnsProvider).trim() : null;
    const hosting = args.hosting ? String(args.hosting).trim() : null;
    const sslActive = args.sslActive !== false;
    const expiresAt = args.expiresAt && /^\d{4}-\d{2}-\d{2}$/.test(String(args.expiresAt)) ? args.expiresAt : null;
    const annualCost = Number(args.annualCost) || 0;
    const linkedProject = args.linkedProject ? String(args.linkedProject).trim() : null;
    const status = ['ativo', 'expirando', 'pausado', 'venda'].includes(args.status) ? args.status : 'ativo';
    const notes = args.notes ? String(args.notes).trim() : null;
    const cols = `id, domain, registrar, dns_provider AS "dnsProvider", hosting, ssl_active AS "sslActive", expires_at::text AS "expiresAt", annual_cost::float8 AS "annualCost", linked_project AS "linkedProject", status, notes, created_at AS "createdAt", updated_at AS "updatedAt"`;
    if (args.id) {
      const res = await alinhamentoPool.query(
        `UPDATE aln_operacao_domains
            SET domain=$1, registrar=$2, dns_provider=$3, hosting=$4, ssl_active=$5,
                expires_at=$6, annual_cost=$7, linked_project=$8, status=$9, notes=$10, updated_at=NOW()
          WHERE id=$11 AND owner_email=$12 RETURNING ${cols}`,
        [domain, registrar, dnsProvider, hosting, sslActive, expiresAt, annualCost, linkedProject, status, notes, args.id, owner]
      );
      if (!res.rows[0]) throw new Error('Domínio não encontrado.');
      return res.rows[0];
    }
    const res = await alinhamentoPool.query(
      `INSERT INTO aln_operacao_domains
         (owner_email, domain, registrar, dns_provider, hosting, ssl_active, expires_at, annual_cost, linked_project, status, notes)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11) RETURNING ${cols}`,
      [owner, domain, registrar, dnsProvider, hosting, sslActive, expiresAt, annualCost, linkedProject, status, notes]
    );
    return res.rows[0];
  },
  'operacao:deleteDomain': async (req, args = {}) => {
    const owner = await requireOwner(req);
    await ready();
    if (!args.id) throw new Error('ID do domínio não informado.');
    await alinhamentoPool.query('DELETE FROM aln_operacao_domains WHERE id = $1 AND owner_email = $2', [args.id, owner]);
    return { success: true };
  },
};
export const alinhamentoBusinessActions={'alinhamento:routeTri':triRouter,'alinhamento:syncInstagramProfile':instagramHandler('sync')};

export async function lembretesIptvPendentes(owner) {
  await ready();
  const res = await alinhamentoPool.query(
    `SELECT id, nome, plano_nome, telas, valor_mensal::float8 AS valor_mensal,
            data_vencimento::text AS data_vencimento,
            (data_vencimento - CURRENT_DATE)::int AS dias
       FROM aln_iptv_clientes
      WHERE owner_email = $1
        AND status = 'ativo'
        AND (data_vencimento - CURRENT_DATE) BETWEEN 0 AND 1
      ORDER BY data_vencimento ASC, nome ASC`,
    [owner]
  );
  return res.rows.map((c) => {
    const [y, m, d] = String(c.data_vencimento || '').split('-');
    const vencBr = (y && m && d) ? `${d}/${m}/${y}` : c.data_vencimento;
    const amanha = c.dias === 1;
    return {
      chave: `iptv:${c.id}:${c.data_vencimento}`,
      tipo: 'iptv',
      emoji: '📺',
      titulo: amanha ? `IPTV vence amanhã: ${c.nome}` : `IPTV vence hoje: ${c.nome}`,
      texto: `${c.plano_nome} (${c.telas} tela${c.telas > 1 ? 's' : ''}) · R$ ${Number(c.valor_mensal || 0).toFixed(2)} — ${amanha ? 'falta 1 dia' : 'vence hoje'} (${vencBr}).`,
      rota: '/alinhamento/business/iptv/clientes',
    };
  });
}
