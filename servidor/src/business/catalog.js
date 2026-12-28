import { validateSystemStages } from './systems.js';
import {cleanInfrastructureLayers,BUSINESS_LAYERS,layerForKind} from './layers.js';
import {cleanArchitecture} from './architecture.js';
import {cleanCommercial} from './commercial.js';
export const BUSINESS_FIELDS = {
  system: ['name','description','status','stages'],
  infrastructure: ['name','description','client','environment','status','revenue','market','niche','pains','mechanism','offer_definition','layers','architecture','commercial','primary_kpi'],
  module: ['name','kind','description','provider','version','provides','needs','layer','deliverables','cover_url','product','status'],
  connection: ['infrastructure_id','module_id','alias','provider','endpoint','instance','model','credential_ref','notes','status','monthly_cost','layer'],
  tool: ['category','name','provider','pricing_model','cost_monthly','cost_unit','unit_name','notes','plans'],
  strategy: ['name','niche','icp_description','buying_triggers','objections','limiting_beliefs','communication_channels','conversion_points','notes','status'],
  offer: ['strategy_id','market_id','infrastructure_id','name','description','category','positioning','personality','headline','expanded_promise','price','pricing_model','plans','deliverables','guarantee','bonuses','status','notes','one_sentence_offer'],
  agent: ['name','role_description','functions','performance_metrics','context_inputs','strategy_id','module_id','status','notes'],
  persona: ['infrastructure_id','name','profile','characteristics','mindset_pains','central_problem','inaction_cost','desires','aspirations','transformation','language_quotes','objections','triggers','channels','communication_care','status','notes','niche_id'],
  brand: ['infrastructure_id','name','logo_url','voice_tone','personality','keywords','service_terms','avoid_terms','master_message','commercial_message','status','notes'],
  manual: ['infrastructure_id','sales_script','onboarding_plan','support_manual','legal_checklist'],
};
export const BUSINESS_TABLES = {
  system: 'aln_business_systems',
  infrastructure: 'aln_business_infrastructures', module: 'aln_business_modules', connection: 'aln_business_connections',
  tool: 'aln_business_tools', strategy: 'aln_business_strategies', offer: 'aln_business_offers',
  agent: 'aln_business_agents',
  persona: 'aln_business_personas',
  brand: 'aln_business_brands',
  manual: 'aln_business_manuals',
};
const enums = {
  layer: BUSINESS_LAYERS.map(layer=>layer.id),
  kind: ['atendimento','ia','automacao','dados','observabilidade','outro'],
  environment: ['producao','homologacao','desenvolvimento'],
  pricing_model: ['mensal','uso','gratuito','recorrente_mensal','unico','setup_mais_mensal','por_performance','outro'],
  category: ['ferramenta','servidor'],
};
const statuses = {
  system: ['rascunho','configurando','pausada','arquivada'],
  infrastructure: ['planejada','ativa','pausada','arquivada'], connection: ['configurando','ativa','pausada'],
  strategy: ['ativa','rascunho','pausada','arquivada'], offer: ['ativa','rascunho','pausada','arquivada'],
  agent: ['ativo','treinamento','pausado','arquivado'],
  module: ['ativo','inativo'],
  persona: ['ativa','rascunho','arquivada'],
  brand: ['ativa','rascunho','arquivada'],
};
export const CAPABILITY_LIMIT = 12;
const SECRET_NAME = /^[A-Za-z0-9_.:/-]+$/;
const SECRET_PREFIX = /^(sk-|AIza|gsk_|xox[abp]-|ghp_|Bearer)/;
const CAPABILITY = /^[a-z][a-z0-9_-]*(\.[a-z][a-z0-9_-]*)+$/;
export const STARTER_TOOLS = [
  { name: 'Claude', provider: 'Anthropic', pricing_model: 'mensal', cost_monthly: 120.0, cost_unit: 0, unit_name: '', notes: 'Roteiros, raciocínio e engenharia de prompts.' },
  { name: 'Higgsfield', provider: 'Higgsfield AI', pricing_model: 'mensal', cost_monthly: 200.0, cost_unit: 0, unit_name: '', notes: 'Geração e síntese de avatares de IA realistas.' },
  { name: 'Evolution API', provider: 'Self-hosted', pricing_model: 'gratuito', cost_monthly: 0.0, cost_unit: 0, unit_name: '', notes: 'Gateway de WhatsApp na VPS.' },
  { name: 'OpenAI GPT-4o', provider: 'OpenAI', pricing_model: 'uso', cost_monthly: 0.0, cost_unit: 0.02, unit_name: '1k tokens', notes: 'Geração e completude de texto multimodal.' },
];
export const STARTER_MODULES = [
  { name: 'Atendimento · WhatsApp', kind: 'atendimento', provider: 'Evolution API',
    description: 'Canal de atendimento, sessões e mensagens via Evolution API.',
    provides: ['canal.mensagens'], needs: ['cerebro.resposta'],
    tools: ['Evolution API'] },
  { name: 'Inteligência · LLMs', kind: 'ia', provider: 'A definir',
    description: 'Camada de modelos para agentes, geração e interpretação de mensagens.',
    provides: ['cerebro.resposta'], needs: ['canal.mensagens'],
    tools: ['Claude', 'OpenAI GPT-4o'] },
  { name: 'Avatares de IA · Genjutsu', kind: 'ia', provider: 'Claude + Higgsfield',
    description: 'Criação e animação de avatares com roteiro de IA e síntese de vídeo.',
    provides: ['avatar.video', 'cerebro.resposta'], needs: [],
    tools: ['Claude', 'Higgsfield'] },
  {name:'Dados · Memória do negócio',kind:'dados',provider:'A definir',description:'Histórico, CRM, conhecimento e dados do processo com contexto.',provides:['dados.contexto'],needs:[],tools:[]},
  {name:'Orquestração · Fluxos e filas',kind:'automacao',provider:'A definir',description:'Gatilhos, integrações, SOPs, erros e handoff para executar ações.',provides:['execucao.fluxos'],needs:[],tools:[]},
  {name:'Governança · Resultados e confiança',kind:'observabilidade',provider:'A definir',description:'KPIs, evidências, rastreabilidade, revisão humana, segurança e custo por execução.',provides:['governanca.rastreio'],needs:[],tools:[]},
];
export const businessError = (message, statusCode = 400) => Object.assign(new Error(message), { statusCode });
const capabilities = (value, field) => {
  const items = Array.isArray(value) ? value : [];
  const clean = [...new Set(items.map((item) => String(item).trim().toLowerCase()).filter(Boolean))];
  if (clean.length > CAPABILITY_LIMIT) throw businessError(`Campo ${field} aceita até ${CAPABILITY_LIMIT} capacidades.`);
  if (clean.some((item) => item.length > 80 || !CAPABILITY.test(item)))
    throw businessError(`Campo ${field} deve usar o formato dominio.capacidade (ex.: canal.mensagens).`);
  return clean;
};
export const businessId = (value) => {
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(String(value)))
    throw businessError('Identificador inválido.');
  return value;
};
export const businessTable = (entity) => {
  if (!Object.hasOwn(BUSINESS_TABLES, entity)) throw businessError('Cadastro inválido.');
  return BUSINESS_TABLES[entity];
};
const LIST_FIELDS = ['buying_triggers','objections','limiting_beliefs','communication_channels','conversion_points','deliverables','bonuses','functions','context_inputs'];
const cleanTextList = (value) => {
  const items = Array.isArray(value) ? value : (typeof value === 'string' ? value.split(/[\n,;]+/) : []);
  return [...new Set(items.map((i) => String(i).trim()).filter(Boolean))].slice(0, 30);
};

export const cleanPerformanceMetrics = (value) => {
  let items = value;
  if (typeof items === 'string') {
    try { items = JSON.parse(items); } catch {
      items = items.split(/[\n,;]+/).map((s) => ({ name: s.trim() }));
    }
  }
  if (!Array.isArray(items)) return [];
  return items.map((m, idx) => {
    if (!m) return null;
    if (typeof m === 'string') {
      const name = m.trim().slice(0, 80);
      return name ? { id: `m_${idx}`, name, target: '', unit: '' } : null;
    }
    if (typeof m === 'object') {
      const name = String(m.name || '').trim().slice(0, 80);
      if (!name) return null;
      return {
        id: String(m.id || `m_${idx}`),
        name,
        target: String(m.target || '').trim().slice(0, 80),
        unit: String(m.unit || '').trim().slice(0, 20),
      };
    }
    return null;
  }).filter(Boolean).slice(0, 30);
};

export const cleanToolPlans = (value) => {
  let items = value;
  if (typeof items === 'string') {
    try { items = JSON.parse(items); } catch { items = []; }
  }
  if (!Array.isArray(items)) return [];
  return items.map((p, idx) => {
    if (!p || typeof p !== 'object') return null;
    const name = String(p.name || '').trim().slice(0, 100);
    if (!name) return null;
    const rawPrice = Number(p.price ?? p.cost_monthly ?? 0);
    const price = Number.isFinite(rawPrice) && rawPrice >= 0 ? Math.round(rawPrice * 100) / 100 : 0;
    const billingCycle = ['mensal','anual','uso','unico'].includes(p.billing_cycle) ? p.billing_cycle : 'mensal';
    const features = Array.isArray(p.features)
      ? p.features.map((f) => String(f).trim()).filter(Boolean).slice(0, 20)
      : (typeof p.features === 'string' && p.features.trim() ? [p.features.trim()] : []);
    return {
      id: String(p.id || `plan_${Date.now()}_${idx}`),
      name,
      price,
      billing_cycle: billingCycle,
      features,
      is_active: Boolean(p.is_active),
    };
  }).filter(Boolean).slice(0, 30);
};

const cleanOfferPlans = (value) => {
  let items = value;
  if (typeof items === 'string') {
    try { items = JSON.parse(items); } catch { items = []; }
  }
  if (!Array.isArray(items)) return [];
  const models = new Set(['DIY','DWY','DFY']);
  return items.map((plan, index) => {
    if (!plan || typeof plan !== 'object') return null;
    const name = String(plan.name || '').trim().slice(0, 120);
    if (!name) return null;
    const model = String(plan.model || 'DIY').trim().toUpperCase();
    if (!models.has(model)) throw businessError('Modelo do plano deve ser DIY, DWY ou DFY.');
    const money = (key) => {
      const amount = Number(plan[key] ?? 0);
      if (!Number.isFinite(amount) || amount < 0 || amount > 9999999999.99) throw businessError('Valor do plano inválido.');
      return Math.round(amount * 100) / 100;
    };
    const bullets = Array.isArray(plan.bullets) ? plan.bullets.map(item => String(item).trim()).filter(Boolean).slice(0, 20) : [];
    return { id: String(plan.id || `offer_plan_${index + 1}`), name, model,
      headline: String(plan.headline || '').trim().slice(0, 255), bullets,
      setup_price: money('setup_price'), monthly_price: money('monthly_price') };
  }).filter(Boolean).slice(0, 12);
};

export const validateBusiness = (entity, input) => {
  businessTable(entity);
  const values = {};
  for (const field of BUSINESS_FIELDS[entity]) {
    if(field==='layers'){values.layers=cleanInfrastructureLayers(input.layers);continue;}
    if(field==='architecture'){values.architecture=cleanArchitecture(input.architecture);continue;}
    if(field==='commercial'){values.commercial=cleanCommercial(input.commercial);continue;}
    if (field === 'stages') { values[field] = validateSystemStages(input[field]); continue; }
    if (field === 'plans' && entity === 'offer') { values[field] = cleanOfferPlans(input[field]); continue; }
    if (field === 'one_sentence_offer') { values[field] = typeof input[field] === 'object' && input[field] !== null ? input[field] : {}; continue; }
    // Banco de módulos por infra: `product` é a chave da infra (imobgrowth, growth-restaurante…).
    if (field === 'product') {
      const p = String(input.product ?? '').trim().toLowerCase();
      values.product = /^[a-z0-9][a-z0-9-]{0,39}$/.test(p) ? p : 'imobgrowth';
      continue;
    }
    if (field === 'primary_kpi') { values[field] = typeof input[field] === 'object' && input[field] !== null ? input[field] : {}; continue; }
    if (field === 'plans') {
      values[field] = cleanToolPlans(input[field]);
      continue;
    }
    if (field === 'performance_metrics') {
      values[field] = cleanPerformanceMetrics(input[field]);
      continue;
    }
    if (['strategy_id', 'market_id', 'infrastructure_id', 'module_id'].includes(field)) {
      const v = input[field];
      values[field] = v ? businessId(v) : null;
      continue;
    }
    // `niche_id` é o id do nicho dentro do JSON do mercado, não um UUID.
    if (field.endsWith('_id') && field !== 'niche_id') { values[field] = businessId(input[field]); continue; }
    if (['provides','needs'].includes(field)) { values[field] = capabilities(input[field], field); continue; }
    if (LIST_FIELDS.includes(field) && !(entity === 'persona' && field === 'objections')) { values[field] = cleanTextList(input[field]); continue; }
    if (['revenue','monthly_cost','cost_monthly','price'].includes(field)) {
      const amount = Number(input[field] ?? 0);
      if (!Number.isFinite(amount) || amount < 0 || amount > 9999999999.99) {
        throw businessError(field === 'price' ? 'Valor da oferta inválido.' : 'Valor mensal inválido.');
      }
      values[field] = Math.round(amount * 100) / 100;
      continue;
    }
    if (field === 'cost_unit') {
      const amount = Number(input[field] ?? 0);
      if (!Number.isFinite(amount) || amount < 0 || amount > 9999999999.9999) throw businessError('Custo unitário inválido.');
      values[field] = Math.round(amount * 10000) / 10000;
      continue;
    }
    let value = String(input[field] ?? '').trim();
    if(field==='layer' && !value)value=entity==='connection'?'':layerForKind(input.kind);
    if(field==='status' && entity==='module' && !value)value='ativo';
    if (field === 'category' && !value) value = entity === 'offer' ? 'Oferta' : 'ferramenta';
    if (field === 'pricing_model' && !value) value = entity === 'offer' ? 'recorrente_mensal' : 'mensal';
    // A tabela de ofertas não aceita os valores de ferramenta (check constraint).
    if (field === 'pricing_model' && entity === 'offer') value = { mensal: 'recorrente_mensal', uso: 'outro', gratuito: 'outro' }[value] ?? value;
    const TEXT_LIMITS = {
      pains: 10000,
      mechanism: 10000,
      offer_definition: 10000,
      description: 10000,
      expanded_promise: 10000,
      notes: 10000,
      icp_description: 10000,
      role_description: 10000,
      profile: 10000,
      characteristics: 10000,
      mindset_pains: 10000,
      central_problem: 10000,
      inaction_cost: 10000,
      desires: 10000,
      aspirations: 10000,
      transformation: 10000,
      language_quotes: 10000,
      objections: 10000,
      triggers: 10000,
      channels: 10000,
      communication_care: 10000,
      voice_tone: 10000,
      personality: entity === 'offer' ? 1000 : 10000,
      positioning: 1000,
      keywords: 10000,
      service_terms: 10000,
      sales_script: 10000,
      onboarding_plan: 10000,
      support_manual: 10000,
      legal_checklist: 10000,
      avoid_terms: 10000,
      master_message: 10000,
      commercial_message: 10000,
      logo_url: 10000,
      cover_url: 2048,
      headline: 255,
      guarantee: 255,
      endpoint: 2048,
      credential_ref: 255,
      version: 80,
      unit_name: 80,
    };
    const limit = entity === 'offer' && field === 'category'
      ? null
      : (TEXT_LIMITS[field] ?? 160);
    if (limit != null && value.length > limit) {
      if (entity === 'offer' && ['headline', 'guarantee', 'name'].includes(field)) {
        value = value.slice(0, limit).trim();
      } else {
        throw businessError(`Campo ${field} excede ${limit} caracteres.`);
      }
    }
    if (field === 'credential_ref' && value && (!SECRET_NAME.test(value) || SECRET_PREFIX.test(value)))
      throw businessError('Informe só o nome do segredo (ex.: EVOLUTION_KEY_CLIENTE), nunca a chave em si.');
    if (['name','alias'].includes(field) && !value) throw businessError('Informe um nome.');
    const allowed = field === 'status'
      ? statuses[entity]
      : (entity === 'offer' && field === 'category' ? null : enums[field]);
    if (allowed && !(entity === 'connection' && field === 'layer' && !value) && !allowed.includes(value)) throw businessError(`Campo ${field} inválido.`);
    if (entity === 'infrastructure' && ['market','niche','pains','mechanism','offer_definition'].includes(field) && !value) throw businessError('Complete Mercado → Nicho → Dores → Mecanismo → Oferta antes de salvar a infraestrutura.');
    values[field] = value;
  }
  if (values.endpoint) {
    let url;
    try { url = new URL(values.endpoint); } catch { throw businessError('Informe um endereço HTTP ou HTTPS válido.'); }
    if (!['http:','https:'].includes(url.protocol) || url.username || url.password || url.search || url.hash)
      throw businessError('Use um endereço HTTP ou HTTPS sem credenciais, parâmetros ou fragmentos.');
  }
  return values;
};
