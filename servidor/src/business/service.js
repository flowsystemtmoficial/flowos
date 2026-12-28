import { BUSINESS_FIELDS, STARTER_MODULES, STARTER_TOOLS, businessTable, businessId, businessError, validateBusiness } from './catalog.js';
import { infraReadiness } from './readiness.js';
import {BUSINESS_LAYERS,cleanInfrastructureLayers,infrastructureLayerSummary,layerForKind} from './layers.js';
import {cleanArchitecture} from './architecture.js';
import {cleanCommercial} from './commercial.js';
import {createGrowthService} from './growth-service.js';

export const createBusinessService = (pool,{dataSourcesForOwner=async()=>[]}={}) => {
  const growth=createGrowthService(pool);
  const query = async (sql, args) => (await pool.query(sql, args)).rows;
  const list = async (owner) => {
    const [infrastructures, modules, connections, tools, moduleTools, strategies, offers, offerPlans, agents, systemRows, personas, brands, manuals] = await Promise.all([
      query(`SELECT i.*, COALESCE(SUM(c.monthly_cost),0)::float8 AS monthly_cost,
        i.revenue::float8 AS revenue, COUNT(c.id)::int AS module_count
        FROM aln_business_infrastructures i LEFT JOIN aln_business_connections c
        ON c.infrastructure_id = i.id AND c.owner_email = i.owner_email
        WHERE i.owner_email = $1 GROUP BY i.id ORDER BY i.created_at DESC`, [owner]),
      query(`SELECT m.*, COUNT(DISTINCT c.infrastructure_id)::int AS usage_count
        FROM aln_business_modules m LEFT JOIN aln_business_connections c
        ON c.module_id = m.id AND c.owner_email = m.owner_email
        WHERE m.owner_email = $1 GROUP BY m.id ORDER BY m.name`, [owner]),
      query(`SELECT c.*, c.monthly_cost::float8 AS monthly_cost, m.name AS module_name, m.kind, m.version,
        m.provides, m.needs,COALESCE(NULLIF(c.layer,''),m.layer) AS layer
        FROM aln_business_connections c JOIN aln_business_modules m ON m.id = c.module_id AND m.owner_email = c.owner_email
        WHERE c.owner_email = $1 ORDER BY c.created_at`, [owner]),
      query(`SELECT t.*, t.cost_monthly::float8 AS cost_monthly, t.cost_unit::float8 AS cost_unit,
        COUNT(DISTINCT mt.module_id)::int AS module_count
        FROM aln_business_tools t LEFT JOIN aln_business_module_tools mt
        ON mt.tool_id = t.id AND mt.owner_email = t.owner_email
        WHERE t.owner_email = $1 GROUP BY t.id ORDER BY t.name`, [owner]),
      query(`SELECT mt.module_id, mt.plan_id, mt.plan_name,
        COALESCE(NULLIF(mt.cost_monthly, 0), t.cost_monthly, 0)::float8 AS cost_monthly,
        t.id AS id, t.name, t.provider, t.category, t.pricing_model, t.plans,
        t.cost_monthly::float8 AS tool_default_cost, t.cost_unit::float8 AS cost_unit, t.unit_name
        FROM aln_business_module_tools mt
        JOIN aln_business_tools t ON t.id = mt.tool_id AND t.owner_email = mt.owner_email
        WHERE mt.owner_email = $1 ORDER BY t.name`, [owner]),
      query(`SELECT s.*, COUNT(o.id)::int AS offer_count
        FROM aln_business_strategies s LEFT JOIN aln_business_offers o
        ON o.strategy_id = s.id AND o.owner_email = s.owner_email
        WHERE s.owner_email = $1 GROUP BY s.id ORDER BY s.created_at DESC`, [owner]),
      query(`SELECT o.*, o.price::float8 AS price, s.name AS strategy_name, m.name AS market_name, i.name AS infrastructure_name
        FROM aln_business_offers o 
        LEFT JOIN aln_business_strategies s ON s.id = o.strategy_id AND s.owner_email = o.owner_email
        LEFT JOIN aln_business_markets m ON m.id = o.market_id AND m.owner_email = o.owner_email
        LEFT JOIN aln_business_infrastructures i ON i.id = o.infrastructure_id AND i.owner_email = o.owner_email
        WHERE o.owner_email = $1 ORDER BY o.created_at DESC`, [owner]),
      query(`SELECT p.*, p.setup_price::float8 AS setup_price, p.monthly_price::float8 AS monthly_price
        FROM aln_business_offer_plans p
        WHERE p.owner_email = $1 ORDER BY p.offer_id, p.order_index, p.created_at`, [owner]),
      query(`SELECT a.*, s.name AS strategy_name, m.name AS module_name
        FROM aln_business_agents a
        LEFT JOIN aln_business_strategies s ON s.id = a.strategy_id AND s.owner_email = a.owner_email
        LEFT JOIN aln_business_modules m ON m.id = a.module_id AND m.owner_email = a.owner_email
        WHERE a.owner_email = $1 ORDER BY a.created_at DESC`, [owner]),
      query('SELECT * FROM aln_business_systems WHERE owner_email = $1 ORDER BY created_at DESC', [owner]),
      query(`SELECT p.*, i.name AS infrastructure_name
        FROM aln_business_personas p
        LEFT JOIN aln_business_infrastructures i ON i.id = p.infrastructure_id AND i.owner_email = p.owner_email
        WHERE p.owner_email = $1 ORDER BY p.updated_at DESC`, [owner]),
      query(`SELECT b.*, i.name AS infrastructure_name
        FROM aln_business_brands b
        LEFT JOIN aln_business_infrastructures i ON i.id = b.infrastructure_id AND i.owner_email = b.owner_email
        WHERE b.owner_email = $1 ORDER BY b.updated_at DESC`, [owner]),
      query('SELECT * FROM aln_business_manuals WHERE owner_email = $1', [owner]),
    ]);
    const enrichedModuleTools = moduleTools.map((mt) => {
      let plans = mt.plans;
      if (typeof plans === 'string') {
        try { plans = JSON.parse(plans); } catch { plans = []; }
      }
      return {
        ...mt,
        plans: Array.isArray(plans) ? plans : [],
        cost_monthly: Number(mt.cost_monthly || 0),
      };
    });
    const enrichedModules = modules.map((m) => {
      const toolsOfModule = enrichedModuleTools.filter((mt) => mt.module_id === m.id);
      const totalToolCost = Math.round(toolsOfModule.reduce((acc, t) => acc + (t.cost_monthly || 0), 0) * 100) / 100;
      return { ...m,layer:m.layer||layerForKind(m.kind), tools: toolsOfModule, total_tool_cost: totalToolCost };
    });
    const normalizedOffers = offers.map((offer) => {
      let legacyPlans = offer.plans;
      if (typeof legacyPlans === 'string') {
        try { legacyPlans = JSON.parse(legacyPlans); } catch { legacyPlans = []; }
      }
      const relatedPlans = (offerPlans || []).filter((plan) => plan.offer_id === offer.id).map((plan) => ({
        id: plan.id,
        name: plan.name,
        model: plan.model,
        headline: plan.headline,
        bullets: Array.isArray(plan.bullets) ? plan.bullets : [],
        setup_price: Number(plan.setup_price || 0),
        monthly_price: Number(plan.monthly_price || 0),
      }));
      return { ...offer, plans: relatedPlans.length ? relatedPlans : (Array.isArray(legacyPlans) ? legacyPlans : []) };
    });
    const enrichedStrategies = strategies.map((s) => ({
      ...s,
      offers: normalizedOffers.filter((o) => o.strategy_id === s.id),
    }));
    const dataSources=await dataSourcesForOwner(owner);
    const enriched = infrastructures.map((infra) => ({
      ...infra,
      margin: Math.round((infra.revenue - infra.monthly_cost) * 100) / 100,
      readiness: infraReadiness(connections.filter((c) => c.infrastructure_id === infra.id)),
      architecture: cleanArchitecture(infra.architecture || {}),
      commercial: cleanCommercial(infra.commercial || {}),
      // Leitura tolerante: dado legado fora das regras atuais não pode derrubar a listagem.
      layers: (() => { try { return cleanInfrastructureLayers(infra.layers || {}); } catch { return infra.layers || {}; } })(),
      primary_kpi: typeof infra.primary_kpi === 'object' && infra.primary_kpi !== null ? infra.primary_kpi : {},
      data_sources:dataSources.filter(source=>source.infrastructure_id===infra.id),
      layer_summary: infrastructureLayerSummary(infra.layers,connections.filter(c=>c.infrastructure_id===infra.id),dataSources.filter(source=>source.infrastructure_id===infra.id)),
    }));
    const enrichedTools = tools.map((t) => {
      let plans = t.plans;
      if (typeof plans === 'string') {
        try { plans = JSON.parse(plans); } catch { plans = []; }
      }
      return { ...t, plans: Array.isArray(plans) ? plans : [] };
    });
    const enrichedAgents = (agents || []).map((a) => {
      let metrics = a.performance_metrics;
      if (typeof metrics === 'string') {
        try { metrics = JSON.parse(metrics); } catch { metrics = []; }
      }
      return { ...a, performance_metrics: Array.isArray(metrics) ? metrics : [] };
    });
    return { infrastructures: enriched, modules: enrichedModules, connections, tools: enrichedTools, strategies: enrichedStrategies, offers: normalizedOffers, offer_plans: offerPlans, agents: enrichedAgents, systems: systemRows, personas, brands, manuals,...await growth.growthList(owner) };
  };
  const save = async (owner, args) => {
    const table = businessTable(args.entity);
    const preserved=args.entity==='infrastructure'?['layers','architecture','commercial','primary_kpi']:args.entity==='module'?['layer','deliverables','cover_url','status']:args.entity==='offer'?['plans']:args.entity==='persona'?['triggers','channels','communication_care','niche_id']:args.entity==='brand'?['service_terms']:[];
    const missing=preserved.filter(field=>args[field]===undefined);
    if(args.id && missing.length) {
      const existing=await query(`SELECT ${missing.join(',')} FROM ${table} WHERE id=$1 AND owner_email=$2`,[businessId(args.id),owner]);
      if(!existing.length)throw businessError('Cadastro não encontrado.',404);
      args={...args,...existing[0]};
    }
    // Clientes que salvam a infraestrutura sem enviar o inventário não podem apagá-lo.
    if(args.entity==='infrastructure' && args.id && args.layers && typeof args.layers==='object' && !Array.isArray(args.layers)
      && Object.values(args.layers).some(layer=>layer && typeof layer==='object' && layer.items===undefined)) {
      const current=await query('SELECT layers FROM aln_business_infrastructures WHERE id=$1 AND owner_email=$2',[businessId(args.id),owner]);
      const stored=current[0]?.layers || {};
      args={...args,layers:Object.fromEntries(Object.entries(args.layers).map(([key,layer])=>[key,
        layer && typeof layer==='object' && !Array.isArray(layer) && layer.items===undefined && Array.isArray(stored[key]?.items)?{...layer,items:stored[key].items}:layer]))};
    }
    const values = validateBusiness(args.entity, args);
    const fields = BUSINESS_FIELDS[args.entity];
    const params = fields.map((field) => (['layers','architecture','commercial','one_sentence_offer','primary_kpi'].includes(field)?JSON.stringify(values[field] || {}):['plans', 'performance_metrics', 'stages'].includes(field) ? JSON.stringify(values[field] || []) : values[field]));
    if (args.entity === 'system') {
      const ids = [...new Set(values.stages.map((stage) => stage.agent_id).filter(Boolean))];
      if (ids.length) {
        const found = await query('SELECT id FROM aln_business_agents WHERE owner_email = $1 AND id = ANY($2::uuid[])', [owner, ids]);
        if (found.length !== ids.length) throw businessError('Agente indisponível para este sistema.', 404);
      }
    }
    if (args.entity === 'connection') {
      const parents = await query(`SELECT i.id FROM aln_business_infrastructures i
        JOIN aln_business_modules m ON m.owner_email = i.owner_email
        WHERE i.id = $1 AND m.id = $2 AND i.owner_email = $3`, [values.infrastructure_id, values.module_id, owner]);
      if (!parents.length) throw businessError('Infraestrutura ou módulo indisponível.', 404);
      if (!args.id) {
        const mod = await query('SELECT status FROM aln_business_modules WHERE id = $1 AND owner_email = $2', [values.module_id, owner]);
        if (mod[0]?.status === 'inativo') throw businessError('Módulo desativado. Ative-o no Banco de Módulos antes de conectar.');
      }
    }
    if (args.entity === 'offer') {
      if (values.strategy_id) {
        const strat = await query(`SELECT id FROM aln_business_strategies WHERE id = $1 AND owner_email = $2`, [values.strategy_id, owner]);
        if (!strat.length) throw businessError('Mapa estratégico não encontrado.', 404);
      }
      if (values.market_id) {
        const mkt = await query(`SELECT id FROM aln_business_markets WHERE id = $1 AND owner_email = $2`, [values.market_id, owner]);
        if (!mkt.length) throw businessError('Mercado não encontrado.', 404);
      }
      if (values.infrastructure_id) {
        const infra = await query(`SELECT id FROM aln_business_infrastructures WHERE id = $1 AND owner_email = $2`, [values.infrastructure_id, owner]);
        if (!infra.length) throw businessError('Infraestrutura não encontrada.', 404);
      }
    }
    if (args.entity === 'agent') {
      if (values.strategy_id) {
        const strat = await query(`SELECT id FROM aln_business_strategies WHERE id = $1 AND owner_email = $2`, [values.strategy_id, owner]);
        if (!strat.length) throw businessError('Mapa estratégico não encontrado.', 404);
      }
      if (values.module_id) {
        const mod = await query(`SELECT id FROM aln_business_modules WHERE id = $1 AND owner_email = $2`, [values.module_id, owner]);
        if (!mod.length) throw businessError('Módulo não encontrado.', 404);
      }
    }
    if (['persona', 'brand', 'manual'].includes(args.entity)) {
      const infra = await query('SELECT id FROM aln_business_infrastructures WHERE id = $1 AND owner_email = $2', [businessId(values.infrastructure_id), owner]);
      if (!infra.length) throw businessError('Selecione uma infraestrutura disponível.', 404);
    }
    try {
      const rows = args.id
        ? await query(`UPDATE ${table} SET ${fields.map((f, i) => `${f} = $${i + 1}`).join(',')}, updated_at = NOW()
          WHERE id = $${fields.length + 1} AND owner_email = $${fields.length + 2} RETURNING id`, [...params, businessId(args.id), owner])
        : await query(`INSERT INTO ${table} (${fields.join(',')}, owner_email)
          VALUES (${[...params, owner].map((_, i) => `$${i + 1}`).join(',')}) RETURNING id`, [...params, owner]);
      if (!rows.length) throw businessError('Cadastro não encontrado.', 404);
      const record = rows[0];

      // Cada plano é persistido como entidade própria, sempre isolado pelo
      // proprietário e vinculado à oferta. O campo JSONB continua sendo salvo
      // para compatibilidade com clientes antigos.
      if (args.entity === 'offer') {
        const plans = Array.isArray(values.plans) ? values.plans : [];
        await query('DELETE FROM aln_business_offer_plans WHERE offer_id = $1 AND owner_email = $2', [record.id, owner]);
        for (const [index, plan] of plans.entries()) {
          await query(`INSERT INTO aln_business_offer_plans
            (owner_email, offer_id, name, model, headline, bullets, setup_price, monthly_price, order_index)
            VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)`,
            [owner, record.id, plan.name, plan.model, plan.headline || '', plan.bullets || [], plan.setup_price || 0, plan.monthly_price || 0, index]);
        }
      }

      // Se for módulo e veio tools ou tool_ids, sincroniza as ferramentas vinculadas com seus planos e custos
      if (args.entity === 'module' && (args.tools !== undefined || args.tool_ids !== undefined)) {
        const targetTools = [];
        if (Array.isArray(args.tool_ids)) {
          for (const tid of args.tool_ids) targetTools.push({ tool_id: businessId(tid), plan_id: '', plan_name: '', cost_monthly: 0 });
        }
        if (Array.isArray(args.tools)) {
          for (const toolItem of args.tools) {
            if (!toolItem) continue;
            if (typeof toolItem === 'string') {
              const name = toolItem.trim();
              if (!name) continue;
              let existing = await query(`SELECT id, cost_monthly FROM aln_business_tools WHERE owner_email = $1 AND LOWER(name) = LOWER($2)`, [owner, name]);
              if (!existing.length) {
                existing = await query(`INSERT INTO aln_business_tools (owner_email, name, cost_monthly) VALUES ($1, $2, 0) RETURNING id, cost_monthly`, [owner, name]);
              }
              targetTools.push({ tool_id: existing[0].id, plan_id: '', plan_name: '', cost_monthly: Number(existing[0].cost_monthly || 0) });
            } else if (typeof toolItem === 'object') {
              const tid = toolItem.tool_id || toolItem.id;
              let toolRecord;
              if (tid) {
                const found = await query(`SELECT id, name, plans, cost_monthly FROM aln_business_tools WHERE id = $1 AND owner_email = $2`, [businessId(tid), owner]);
                if (found.length) toolRecord = found[0];
              } else if (toolItem.name) {
                const name = String(toolItem.name).trim();
                let existing = await query(`SELECT id, name, plans, cost_monthly FROM aln_business_tools WHERE owner_email = $1 AND LOWER(name) = LOWER($2)`, [owner, name]);
                if (!existing.length) {
                  existing = await query(`INSERT INTO aln_business_tools (owner_email, name, cost_monthly) VALUES ($1, $2, 0) RETURNING id, name, plans, cost_monthly`, [owner, name]);
                }
                toolRecord = existing[0];
              }
              if (toolRecord) {
                let planId = String(toolItem.plan_id || '').trim();
                let planName = String(toolItem.plan_name || '').trim();
                let cost = Number(toolItem.cost_monthly);
                if (planId) {
                  let plans = toolRecord.plans;
                  if (typeof plans === 'string') { try { plans = JSON.parse(plans); } catch { plans = []; } }
                  if (Array.isArray(plans)) {
                    const matched = plans.find((p) => p.id === planId);
                    if (matched) {
                      planName = matched.name || planName;
                      if (!Number.isFinite(cost)) {
                        cost = Number(matched.price ?? matched.cost_monthly ?? 0);
                      }
                    }
                  }
                }
                if (!Number.isFinite(cost) || cost < 0) {
                  cost = Number(toolRecord.cost_monthly || 0);
                }
                targetTools.push({
                  tool_id: toolRecord.id,
                  plan_id: planId,
                  plan_name: planName,
                  cost_monthly: Math.round(cost * 100) / 100,
                });
              }
            }
          }
        }
        await query(`DELETE FROM aln_business_module_tools WHERE module_id = $1 AND owner_email = $2`, [record.id, owner]);
        for (const t of targetTools) {
          await query(`INSERT INTO aln_business_module_tools (owner_email, module_id, tool_id, plan_id, plan_name, cost_monthly)
            VALUES ($1, $2, $3, $4, $5, $6)
            ON CONFLICT (module_id, tool_id) DO UPDATE SET plan_id = EXCLUDED.plan_id, plan_name = EXCLUDED.plan_name, cost_monthly = EXCLUDED.cost_monthly`,
            [owner, record.id, t.tool_id, t.plan_id, t.plan_name, t.cost_monthly]);
        }
      }

      return record;
    } catch (error) {
      if (error.code === '23505') throw businessError('Este nome já está em uso. Escolha outro.', 409);
      throw error;
    }
  };
  const remove = async (owner, args) => {
    const table = businessTable(args.entity);
    if(args.entity==='infrastructure'){
      const system=await query('SELECT system_key FROM aln_business_infrastructures WHERE id=$1 AND owner_email=$2',[businessId(args.id),owner]);
      if(system[0]?.system_key)throw businessError('Infraestrutura do sistema não pode ser excluída.',409);
      const activity=await query('SELECT id FROM aln_business_proposals WHERE infrastructure_id=$1 AND owner_email=$2 UNION ALL SELECT id FROM aln_business_results WHERE infrastructure_id=$1 AND owner_email=$2 UNION ALL SELECT id FROM aln_business_finance WHERE infrastructure_id=$1 AND owner_email=$2 LIMIT 1',[businessId(args.id),owner]);
      if(activity.length)throw businessError('Esta infraestrutura possui histórico comercial, resultados ou financeiro. Arquive-a para preservar os registros.',409);
    }
    try {
      let rows;
      if (args.entity === 'module') {
        // O FK composto (module_id, owner_email) dos agentes é ON DELETE SET NULL e anularia também o owner_email
        // (NOT NULL). Por isso soltamos o vínculo dos agentes antes. Com force, desconecta também das infraestruturas.
        const client = await pool.connect();
        try {
          await client.query('BEGIN');
          await client.query('UPDATE aln_business_agents SET module_id = NULL WHERE module_id = $1 AND owner_email = $2', [businessId(args.id), owner]);
          if (args.force === true) {
            await client.query('DELETE FROM aln_business_connections WHERE module_id = $1 AND owner_email = $2', [args.id, owner]);
          }
          rows = (await client.query(`DELETE FROM ${table} WHERE id = $1 AND owner_email = $2 RETURNING id`, [args.id, owner])).rows;
          await client.query('COMMIT');
        } catch (error) {
          await client.query('ROLLBACK').catch(() => {});
          throw error;
        } finally {
          client.release();
        }
      } else {
        rows = await query(`DELETE FROM ${table} WHERE id = $1 AND owner_email = $2 RETURNING id`, [businessId(args.id), owner]);
      }
      if (!rows.length) throw businessError('Cadastro não encontrado.', 404);
      return { ok: true };
    } catch (error) {
      if (['23503','23001'].includes(error.code)) {
          const msg = args.entity === 'infrastructure' ? 'Esta infraestrutura possui mapa ou dados vinculados. Arquive-a para preservar o histórico.' : args.entity === 'tool'
          ? 'Remova a ferramenta dos módulos associados antes de excluí-la.'
          : 'Desconecte o módulo das infraestruturas antes de excluí-lo.';
        throw businessError(msg, 409);
      }
      throw error;
    }
  };
  const start = async (owner) => {
    // 1. Cadastrar ferramentas iniciais
    for (const t of STARTER_TOOLS) {
      await query(`INSERT INTO aln_business_tools (owner_email, name, provider, pricing_model, cost_monthly, cost_unit, unit_name, notes)
        VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
        ON CONFLICT (owner_email, name) DO NOTHING`,
        [owner, t.name, t.provider, t.pricing_model, t.cost_monthly, t.cost_unit, t.unit_name, t.notes]);
    }
    // 2. Cadastrar módulos iniciais
    for (const m of STARTER_MODULES) {
      const inserted = await query(`INSERT INTO aln_business_modules (owner_email, name, kind, description, provider, provides, needs,layer)
        VALUES ($1, $2, $3, $4, $5, $6, $7,$8)
        ON CONFLICT (owner_email, name) DO UPDATE SET
          provides = CASE WHEN aln_business_modules.provides = '{}' THEN EXCLUDED.provides ELSE aln_business_modules.provides END,
          needs = CASE WHEN aln_business_modules.needs = '{}' THEN EXCLUDED.needs ELSE aln_business_modules.needs END
        RETURNING id`,
        [owner, m.name, m.kind, m.description, m.provider, m.provides, m.needs,layerForKind(m.kind)]);
      const modId = inserted[0]?.id;
      if (modId && m.tools && m.tools.length) {
        for (const toolName of m.tools) {
          const tRow = await query(`SELECT id FROM aln_business_tools WHERE owner_email = $1 AND name = $2`, [owner, toolName]);
          if (tRow.length) {
            await query(`INSERT INTO aln_business_module_tools (owner_email, module_id, tool_id) VALUES ($1, $2, $3) ON CONFLICT DO NOTHING`,
              [owner, modId, tRow[0].id]);
          }
        }
      }
    }
    return { ok: true };
  };
  // Replica uma stack para outro cliente: mesmos módulos e modelos, sem instância, credencial nem receita.
  const clone = async (owner, args) => {
    const name = String(args.name ?? '').trim();
    if (!name) throw businessError('Informe um nome.');
    if (name.length > 160) throw businessError('Campo name excede 160 caracteres.');
    const rows = await query(`WITH src AS (
        SELECT * FROM aln_business_infrastructures WHERE id = $1 AND owner_email = $2
      ), created AS (
        INSERT INTO aln_business_infrastructures (owner_email,name,description,client,environment,status,revenue,market,niche,pains,mechanism,offer_definition,layers,architecture,commercial)
        SELECT owner_email,$3,description,'',environment,'planejada',0,market,niche,pains,mechanism,offer_definition,
          (SELECT coalesce(jsonb_object_agg(key,value || '{"status":"pendente","owner":"","evidence":""}'::jsonb),'{}'::jsonb) FROM jsonb_each(src.layers)),architecture,commercial FROM src
        WHERE market <> '' AND niche <> '' AND pains <> '' AND mechanism <> '' AND offer_definition <> '' RETURNING id
      ), copied AS (
        INSERT INTO aln_business_connections (owner_email,infrastructure_id,module_id,alias,provider,endpoint,instance,model,credential_ref,notes,status,monthly_cost,layer)
        SELECT c.owner_email,(SELECT id FROM created),c.module_id,c.alias,c.provider,c.endpoint,'',c.model,'',c.notes,'configurando',c.monthly_cost,c.layer
        FROM aln_business_connections c WHERE c.infrastructure_id = $1 AND c.owner_email = $2 AND EXISTS (SELECT 1 FROM created)
        RETURNING id
      ) SELECT id, false AS foundation_missing FROM created
      UNION ALL SELECT id, true AS foundation_missing FROM src WHERE NOT EXISTS (SELECT 1 FROM created)`, [businessId(args.id), owner, name]);
    if (!rows.length) throw businessError('Cadastro não encontrado.', 404);
    if (rows[0].foundation_missing) throw businessError('Complete Mercado → Nicho → Dores → Mecanismo → Oferta na infraestrutura original antes de clonar.', 409);
    return rows[0];
  };
  // Configurações do Financeiro do Negócio (Piso, Pró-labore, Impostos, Reservas)
  const getFinanceSettings = async (owner) => {
    const rows = await query('SELECT * FROM aln_business_finance_settings WHERE owner_email = $1', [owner]);
    if (rows.length) return rows[0];
    return {
      pro_labore: 6000.0,
      tax_regime: 'simples_nacional',
      tax_rate: 6.0,
      tax_fixed_monthly: 0.0,
      reserve_months_target: 6,
      reserve_monthly_contribution: 1500.0,
      current_reserve_balance: 0.0,
      custom_ticket: 3000.0,
    };
  };

  const saveFinanceSettings = async (owner, args = {}) => {
    const proLabore = Number(args.pro_labore ?? 6000);
    const taxRegime = String(args.tax_regime || 'simples_nacional');
    const taxRate = Number(args.tax_rate ?? 6);
    const taxFixedMonthly = Number(args.tax_fixed_monthly ?? 0);
    const reserveMonthsTarget = Number(args.reserve_months_target ?? 6);
    const reserveMonthlyContribution = Number(args.reserve_monthly_contribution ?? 1500);
    const currentReserveBalance = Number(args.current_reserve_balance ?? 0);
    const customTicket = Number(args.custom_ticket ?? 3000);

    const res = await pool.query(`
      INSERT INTO aln_business_finance_settings (
        owner_email, pro_labore, tax_regime, tax_rate, tax_fixed_monthly,
        reserve_months_target, reserve_monthly_contribution, current_reserve_balance, custom_ticket, updated_at
      ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, NOW())
      ON CONFLICT (owner_email) DO UPDATE SET
        pro_labore = EXCLUDED.pro_labore,
        tax_regime = EXCLUDED.tax_regime,
        tax_rate = EXCLUDED.tax_rate,
        tax_fixed_monthly = EXCLUDED.tax_fixed_monthly,
        reserve_months_target = EXCLUDED.reserve_months_target,
        reserve_monthly_contribution = EXCLUDED.reserve_monthly_contribution,
        current_reserve_balance = EXCLUDED.current_reserve_balance,
        custom_ticket = EXCLUDED.custom_ticket,
        updated_at = NOW()
      RETURNING *
    `, [owner, proLabore, taxRegime, taxRate, taxFixedMonthly, reserveMonthsTarget, reserveMonthlyContribution, currentReserveBalance, customTicket]);
    return res.rows[0];
  };

  // Atualiza uma única camada (plano e/ou inventário) sem tocar nas demais.
  const saveInfrastructureLayer = async (owner, args = {}) => {
    const id = businessId(args.id);
    const layer = String(args.layer || '');
    if (!BUSINESS_LAYERS.some((item) => item.id === layer)) throw businessError('Camada de infraestrutura inválida.');
    if (args.plan !== undefined && args.plan !== null && (typeof args.plan !== 'object' || Array.isArray(args.plan))) throw businessError('Plano da camada deve ser um objeto.');
    const rows = await query('SELECT layers FROM aln_business_infrastructures WHERE id=$1 AND owner_email=$2', [id, owner]);
    if (!rows.length) throw businessError('Infraestrutura não encontrada.', 404);
    const current = rows[0].layers && typeof rows[0].layers === 'object' && !Array.isArray(rows[0].layers) ? rows[0].layers : {};
    const patch = {};
    for (const field of ['status', 'plan', 'owner', 'evidence']) if (args.plan?.[field] !== undefined) patch[field] = args.plan[field];
    if (args.items !== undefined) patch.items = args.items;
    const layers = cleanInfrastructureLayers({ ...current, [layer]: { ...(current[layer] || {}), ...patch } });
    const updated = await query('UPDATE aln_business_infrastructures SET layers=$1, updated_at=now() WHERE id=$2 AND owner_email=$3 RETURNING id', [JSON.stringify(layers), id, owner]);
    if (!updated.length) throw businessError('Infraestrutura não encontrada.', 404);
    return { layers };
  };

  return { list, save, remove, saveInfrastructureLayer, start, clone, getFinanceSettings, saveFinanceSettings, ...growth };
};
