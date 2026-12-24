import { createBusinessService } from '../business/service.js';
import { createMarketService } from '../business/market-service.js';
import { createSystemWorkspaceService, isSystemWorkspaceKey } from '../business/system-workspace.js';
import { infraRoute } from './infra-context.js';
import { createSalesFunnelService } from '../business/sales-funnels.js';

// Ações do Jarvis travado numa Infraestrutura de IA. O workspace vem sempre do servidor
// (`infraKey` validado + dono da sessão): nunca de um id citado pela IA.
const clean = (value, max) => String(value ?? '').replace(/\s+/g, ' ').trim().slice(0, max);
const parseJson = value => {
    if (Array.isArray(value)) return value;
    if (typeof value !== 'string' || !value.trim().startsWith('[')) return [];
    try { const parsed = JSON.parse(value); return Array.isArray(parsed) ? parsed : []; } catch { return []; }
};

export const INFRA_ACTION_TYPES = new Set([
    'infra_salvar_nicho', 'infra_salvar_dor', 'infra_salvar_persona',
    'infra_salvar_oferta', 'infra_salvar_camada', 'infra_conectar_modulo',
    'infra_salvar_funil', 'infra_salvar_manual',
]);
// Ações que sobrescrevem ou conectam cobrança: só rodam com confirmação do usuário (ver service.js).
export const INFRA_RISKY_TYPES = ['infra_salvar_oferta', 'infra_salvar_camada', 'infra_conectar_modulo', 'infra_salvar_funil', 'infra_salvar_manual'];

const MANUAL_FIELDS = { vendas: 'sales_script', onboarding: 'onboarding_plan', suporte: 'support_manual', juridico: 'legal_checklist' };

const LAYER_STATUSES = ['pendente', 'definida', 'implantada', 'validada'];
const LAYER_IDS = ['dados', 'inteligencia', 'orquestracao', 'interface', 'governanca'];
const PRICING_MODELS = ['mensal', 'uso', 'gratuito', 'recorrente_mensal', 'unico', 'setup_mais_mensal', 'por_performance', 'outro'];
const same = (a, b) => clean(a, 200).toLowerCase() === clean(b, 200).toLowerCase();
// Copia só os campos que a IA realmente enviou (o resto do cadastro existente é preservado).
const pick = (payload, map) => Object.fromEntries(
    Object.entries(map).filter(([from]) => payload[from] != null && payload[from] !== '').map(([from, to]) => [to, payload[from]]));

// Junta a etapa nova com a gravada: números reais, itens marcados e tarefa já gerada não se perdem.
const mergeStages = (current = [], sent = []) => {
    const used = new Set();
    const merged = sent.filter(e => e && typeof e === 'object').map(e => {
        const old = current.find(o => !used.has(o) && same(o.nome, e.nome));
        if (old) used.add(old);
        const patch = Object.fromEntries(Object.entries(e).filter(([k, v]) => v != null && v !== '' && !['id', 'real', 'tarefa', 'checklist'].includes(k)));
        let checklist = old?.checklist || [];
        if (Array.isArray(e.checklist)) {
            const items = e.checklist.map(c => String(c?.t ?? c ?? '').trim()).filter(Boolean);
            checklist = [
                ...items.map(t => ({ t, ok: Boolean(old?.checklist?.some(c => c.ok && same(c.t, t))) })),
                ...(old?.checklist || []).filter(c => c.ok && !items.some(t => same(c.t, t))),
            ];
        }
        return { ...old, ...patch, checklist };
    });
    // Etapa omitida só sai se não guardar nada medido nem marcado.
    const kept = current.filter(o => !used.has(o) && (o.real != null || o.tarefa || o.checklist?.some(c => c.ok)));
    const ids = new Set();
    return [...merged, ...kept].map((e, i) => {
        let id = e.id || `etapa-${i + 1}`;
        while (ids.has(id)) id = `${id}-${i + 1}`;
        ids.add(id);
        return { ...e, id };
    });
};

export const createInfraActions = (pool, { business } = {}) => {
    const markets = createMarketService(pool);
    const workspace = createSystemWorkspaceService(pool);
    const service = business || createBusinessService(pool);
    const funnels = createSalesFunnelService(pool);

    const loadInfra = async (owner, key) => {
        const find = () => pool.query('SELECT id,name FROM aln_business_infrastructures WHERE owner_email=$1 AND system_key=$2 LIMIT 1', [owner, key]).then(r => r.rows[0] || null);
        const existing = await find();
        if (existing) return existing;
        await workspace.ensureWorkspace(owner, key);
        return find();
    };

    const loadMarket = async (owner, key) => {
        const find = () => pool.query('SELECT * FROM aln_business_markets WHERE owner_email=$1 AND system_key=$2 LIMIT 1', [owner, key]).then(r => r.rows[0] || null);
        const existing = await find();
        if (existing) return existing;
        await workspace.ensureWorkspace(owner, key);
        return find();
    };

    const saveDetails = async (owner, market, patch) => {
        const current = typeof market.details === 'string' ? JSON.parse(market.details) : (market.details || {});
        return markets.save(owner, { id: market.id, name: market.name, status: market.status, revision: market.revision, details: { ...current, ...patch } });
    };

    const handlers = {
        // Cria o nicho ou atualiza a descrição de um nicho com o mesmo nome.
        async infra_salvar_nicho(owner, key, p) {
            const name = clean(p.nome ?? p.name, 120);
            if (!name) return null;
            const market = await loadMarket(owner, key);
            if (!market) return null;
            const details = typeof market.details === 'string' ? JSON.parse(market.details) : (market.details || {});
            const niches = parseJson(details.niches_json).filter(n => n && typeof n === 'object');
            const description = clean(p.descricao ?? p.description, 600);
            const found = niches.find(n => clean(n.name, 120).toLowerCase() === name.toLowerCase());
            if (found) { if (description) found.description = description; }
            else niches.push({ id: `jarvis_${Date.now().toString(36)}`, name, status: 'ativo', description });
            await saveDetails(owner, market, {
                niches_json: JSON.stringify(niches),
                niches: niches.map(n => clean(n.name, 120)).filter(Boolean).join(', '),
            });
            return { label: `🎯 Nicho ${found ? 'atualizado' : 'criado'}: ${name}`, route: `${infraRoute(key)}/nichos`, title: name };
        },
        // Acrescenta uma dor ao mercado (uma por linha), sem duplicar.
        async infra_salvar_dor(owner, key, p) {
            const pain = clean(p.dor ?? p.pain ?? p.texto, 300);
            if (!pain) return null;
            const market = await loadMarket(owner, key);
            if (!market) return null;
            const details = typeof market.details === 'string' ? JSON.parse(market.details) : (market.details || {});
            const current = String(details.pains || '').trim();
            if (current.toLowerCase().includes(pain.toLowerCase())) return { label: `🩹 Dor já cadastrada: ${pain}`, route: `${infraRoute(key)}/dores`, title: pain };
            await saveDetails(owner, market, { pains: current ? `${current}\n- ${pain}` : `- ${pain}` });
            return { label: `🩹 Dor adicionada: ${pain}`, route: `${infraRoute(key)}/dores`, title: pain };
        },
        // Cria a persona ou completa a de mesmo nome (campos não enviados ficam como estão).
        async infra_salvar_persona(owner, key, p) {
            const name = clean(p.nome ?? p.name, 160);
            if (!name) return null;
            const infra = await loadInfra(owner, key);
            if (!infra) return null;
            const data = await service.list(owner);
            const existing = (data.personas || []).find(r => String(r.infrastructure_id) === String(infra.id) && same(r.name, name));
            const patch = pick(p, {
                perfil: 'profile', caracteristicas: 'characteristics', dores: 'mindset_pains', problemaCentral: 'central_problem',
                custoInacao: 'inaction_cost', desejos: 'desires', aspiracoes: 'aspirations', transformacao: 'transformation',
                frases: 'language_quotes', objecoes: 'objections', gatilhos: 'triggers', canais: 'channels',
                cuidados: 'communication_care', notas: 'notes',
            });
            await service.save(owner, { status: 'ativa', ...(existing || {}), ...patch, entity: 'persona', id: existing?.id, infrastructure_id: infra.id, name: existing?.name || name });
            return { label: `🧑 Persona ${existing ? 'atualizada' : 'criada'}: ${name}`, route: `${infraRoute(key)}/personas`, title: name };
        },
        // Cria a oferta da infra ou atualiza a de mesmo nome (ou a única existente). Planos não são tocados.
        async infra_salvar_oferta(owner, key, p) {
            const infra = await loadInfra(owner, key);
            if (!infra) return null;
            const data = await service.list(owner);
            const offers = (data.offers || []).filter(r => String(r.infrastructure_id) === String(infra.id));
            const wanted = clean(p.nome ?? p.name, 255);
            const existing = wanted ? offers.find(r => same(r.name, wanted)) : (offers.length === 1 ? offers[0] : null);
            const name = existing?.name || wanted || clean(infra.name, 255);
            const patch = pick(p, {
                headline: 'headline', promessa: 'expanded_promise', descricao: 'description', posicionamento: 'positioning',
                preco: 'price', entregaveis: 'deliverables', garantia: 'guarantee', bonus: 'bonuses', notas: 'notes',
            });
            if (PRICING_MODELS.includes(p.modeloPreco)) patch.pricing_model = p.modeloPreco;
            const { plans, ...rest } = existing || {}; // planos são relidos do banco pelo serviço
            let marketId = existing?.market_id || null;
            if (!existing) marketId = (await loadMarket(owner, key))?.id || null;
            await service.save(owner, { status: 'rascunho', ...rest, ...patch, entity: 'offer', id: existing?.id, infrastructure_id: infra.id, market_id: marketId, name });
            return { label: `💎 Oferta ${existing ? 'atualizada' : 'criada'}: ${name} (planos não alterados)`, route: `${infraRoute(key)}/oferta`, title: name };
        },
        // Atualiza o plano (status, texto, responsável, evidência) de uma das 5 camadas.
        async infra_salvar_camada(owner, key, p) {
            const layer = clean(p.camada ?? p.layer, 40).toLowerCase();
            if (!LAYER_IDS.includes(layer)) return null;
            const infra = await loadInfra(owner, key);
            if (!infra) return null;
            const plan = {};
            const status = clean(p.status, 20).toLowerCase();
            if (LAYER_STATUSES.includes(status)) plan.status = status;
            if (p.plano != null) plan.plan = clean(p.plano, 4000);
            if (p.responsavel != null) plan.owner = clean(p.responsavel, 160);
            if (p.evidencia != null) plan.evidence = clean(p.evidencia, 4000);
            if (!Object.keys(plan).length) return null;
            await service.saveInfrastructureLayer(owner, { id: infra.id, layer, plan });
            return { label: `🧱 Camada ${layer} atualizada`, route: `${infraRoute(key)}/infraestrutura/${layer}`, title: layer };
        },
        // Conecta à infra um módulo que já existe no Banco de Módulos dela (não cria módulo).
        async infra_conectar_modulo(owner, key, p) {
            const wanted = clean(p.modulo ?? p.module, 160);
            if (!wanted) return null;
            const infra = await loadInfra(owner, key);
            if (!infra) return null;
            const data = await service.list(owner);
            const mod = (data.modules || []).find(m => same(m.name, wanted) && (!m.product || m.product === key));
            if (!mod) return { label: `🔌 Módulo "${wanted}" não existe no Banco de Módulos desta infra; cadastre-o antes`, route: `${infraRoute(key)}/modulos`, title: wanted };
            if ((data.connections || []).some(c => String(c.infrastructure_id) === String(infra.id) && String(c.module_id) === String(mod.id))) {
                return { label: `🔌 Módulo já conectado: ${mod.name}`, route: `${infraRoute(key)}/modulos`, title: mod.name };
            }
            const cost = Number(p.custoMensal);
            await service.save(owner, {
                entity: 'connection', infrastructure_id: infra.id, module_id: mod.id,
                alias: clean(p.apelido, 160) || mod.name, provider: mod.provider || '', status: 'configurando',
                monthly_cost: Number.isFinite(cost) && cost >= 0 ? cost : 0, layer: mod.layer || '',
            });
            return { label: `🔌 Módulo conectado: ${mod.name}`, route: `${infraRoute(key)}/modulos`, title: mod.name };
        },
        // Cria o funil da infra ou atualiza o de mesmo nome. Não exclui.
        async infra_salvar_funil(owner, key, p) {
            const name = clean(p.nome ?? p.name, 120);
            if (!name) return null;
            const existing = (await funnels.list(owner)).find(f => f.kind === 'funil' && f.infra === key && same(f.nome, name));
            const stages = Array.isArray(p.etapas) ? p.etapas : [];
            if (!existing && !stages.length) return null;
            const patch = pick(p, {
                estrategia: 'estrategia', descricao: 'descricao', status: 'status', dataD: 'dataD',
                vendas: 'vendas', ticket: 'ticket', investimento: 'investimento',
            });
            await funnels.save(owner, {
                ...existing, ...patch, kind: 'funil', infra: key, nome: existing?.nome || name,
                etapas: stages.length ? mergeStages(existing?.etapas, stages) : existing.etapas,
            });
            return { label: `🫙 Funil ${existing ? 'atualizado' : 'criado'}: ${name}`, route: `${infraRoute(key)}/funil-de-vendas`, title: name };
        },
        // Grava um dos 4 manuais; os outros três ficam como estão. Sem `clean`: o texto tem quebras de linha.
        async infra_salvar_manual(owner, key, p) {
            const kind = clean(p.manual, 20).toLowerCase();
            const field = MANUAL_FIELDS[kind];
            const text = String(p.texto ?? '').replace(/\r/g, '').trim();
            if (!field || !text) return null;
            const infra = await loadInfra(owner, key);
            if (!infra) return null;
            const data = await service.list(owner);
            const existing = (data.manuals || []).find(r => String(r.infrastructure_id) === String(infra.id)) || {};
            const current = String(existing[field] || '').trim();
            const value = p.modo === 'acrescentar' && current ? `${current}\n\n${text}` : text;
            await service.save(owner, {
                ...Object.fromEntries(Object.values(MANUAL_FIELDS).map(f => [f, existing[f] || ''])),
                [field]: value, entity: 'manual', id: existing.id, infrastructure_id: infra.id,
            });
            return { label: `📘 Manual de ${kind} salvo`, route: `${infraRoute(key)}/manuais`, title: kind };
        },
    };

    /** Executa uma ação `infra_*`; devolve `{type,label,route,title}` ou null quando não aplicável. */
    const run = async (owner, infraKey, type, payload = {}) => {
        if (!isSystemWorkspaceKey(infraKey) || !Object.hasOwn(handlers, type)) return null;
        const result = await handlers[type](owner, infraKey, payload || {});
        return result ? { type, ...result } : null;
    };
    return { run };
};
