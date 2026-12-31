import express from 'express';
import { assertAccess } from './access_guard.js';
import {mentorQueries,mentorMutations,mentorActions} from './routes/triforce_mentor_routes.js';
import { communicationsQueries, communicationsMutations, communicationsActions } from './routes/communications_routes.js';
import { alinhamentoCapsulasQueries, alinhamentoCapsulasMutations } from './routes/alinhamento_capsulas_routes.js';
import fs from 'fs';
import crypto from 'crypto';
import { buildUploadUrl, hasValidUploadGrant, resolveUploadExtension } from './upload_security.js';
import { pool } from './db.js';
import { grillPool } from './db_grill.js';
import { barberPool } from './db_barber.js';
import { fitflowPool } from './db_fitflow.js';

// Import local route modules
import { grillQueries, grillMutations, grillActions } from './routes/grill_routes.js';
import { grillPdvQueries, grillPdvMutations } from './routes/grill_pdv_routes.js';
import { grillSyncQueries, grillSyncMutations, ensureGrillSyncSchema, runClientMutation } from './routes/grill_sync_routes.js';
import { barberQueries, barberMutations } from './routes/barber_routes.js';
import { billingQueries, billingMutations } from './routes/billing_routes.js';
import { trackerQueries, trackerMutations } from './routes/tracker_routes.js';
import { leadsQueries, leadsMutations } from './routes/leads_routes.js';
import { socialQueries, socialMutations } from './routes/social_routes.js';
import { sitesQueries, sitesMutations, ensureSitesDaySchema } from './routes/sites_routes.js';
import { diaryQueries, diaryMutations, ensureDiarySchema } from './routes/diary_routes.js';
import { marketingLinksQueries, marketingLinksMutations, ensureMarketingLinksSchema } from './routes/marketing_links_routes.js';
import { fitflowQueries, fitflowMutations, fitflowActions } from './routes/fitflow_routes.js';
import { autoflowQueries, autoflowMutations, autoflowActions } from './routes/autoflow_routes.js';
import { corretorQueries, corretorMutations } from './routes/corretor_routes.js';
import { imobQueries, imobMutations } from './routes/imobgrowth_routes.js';
import { financeiroQueries, financeiroMutations } from './routes/financeiro_routes.js';
import { cerebroQueries, cerebroMutations } from './routes/cerebro_routes.js';
import { cerebroCursosQueries, cerebroCursosMutations } from './routes/cerebro_cursos_routes.js';
import { cerebroComunidadesQueries, cerebroComunidadesMutations } from './routes/cerebro_comunidades_routes.js';
import { cerebroConhecimentoQueries, cerebroConhecimentoMutations } from './routes/cerebro_conhecimento_routes.js';
import { cerebroAcervoQueries, cerebroAcervoMutations } from './routes/cerebro_acervo_routes.js';
import { cerebroCadernosQueries, cerebroCadernosMutations } from './routes/cerebro_cadernos_routes.js';
import { cerebroAprendizadoQueries, cerebroAprendizadoMutations } from './routes/cerebro_aprendizado_routes.js';
import { cerebroHierarquiaQueries, cerebroHierarquiaMutations } from './routes/cerebro_hierarquia_routes.js';
import { cerebroCamadasQueries, cerebroCamadasMutations } from './routes/cerebro_camadas_routes.js';
import { cerebroPclrQueries, cerebroPclrMutations } from './routes/cerebro_pclr_routes.js';
import { cerebroZonaQueries } from './routes/cerebro_zona_routes.js';
import { alinhamentoQueries, alinhamentoMutations } from './routes/alinhamento_routes.js';
import { alinhamentoBusinessQueries, alinhamentoBusinessMutations, alinhamentoBusinessActions } from './routes/alinhamento_business_routes.js';
import { alinhamentoIdentidadeQueries, alinhamentoIdentidadeMutations } from './routes/alinhamento_identidade_routes.js';
import { infraSiteQueries, infraSiteMutations } from './routes/infra_site_routes.js';
import { alinhamentoPilarQueries, alinhamentoPilarMutations } from './routes/alinhamento_pilar_routes.js';
import { alinhamentoProjetoQueries, alinhamentoProjetoMutations } from './routes/alinhamento_projeto_routes.js';
import { alinhamentoTarefaQueries, alinhamentoTarefaMutations } from './routes/alinhamento_tarefa_routes.js';
import { alinhamentoTriforceQueries, alinhamentoTriforceMutations } from './routes/alinhamento_triforce_routes.js';
import { alinhamentoVidaQueries, alinhamentoVidaMutations } from './routes/alinhamento_vida_routes.js';
import { alinhamentoZonaQueries, alinhamentoZonaMutations } from './routes/alinhamento_zona_routes.js';
import { alinhamentoValoresQueries, alinhamentoValoresMutations } from './routes/alinhamento_valores_routes.js';
import { alinhamentoYinYangQueries } from './routes/alinhamento_yinyang_routes.js';
import { alinhamentoIdForcaQueries, alinhamentoIdForcaMutations } from './routes/alinhamento_idforca_routes.js';
import { alinhamentoViQueries, alinhamentoViMutations } from './routes/alinhamento_vi_routes.js';
import { alinhamentoForcasQueries, alinhamentoForcasMutations } from './routes/alinhamento_forcas_routes.js';
import { alinhamentoSignificadoQueries, alinhamentoSignificadoMutations } from './routes/alinhamento_significado_routes.js';
import { alinhamentoRitualQueries, alinhamentoRitualMutations } from './routes/alinhamento_ritual_routes.js';
import { alinhamentoHabvalQueries, alinhamentoHabvalMutations } from './routes/alinhamento_habval_routes.js';
import { alinhamentoPlanosQueries, alinhamentoPlanosMutations } from './routes/alinhamento_planos_routes.js';
import { alinhamentoPlannerQueries, alinhamentoPlannerMutations } from './routes/alinhamento_planner_routes.js';
import { alinhamentoAcaoQueries, alinhamentoAcaoMutations } from './routes/alinhamento_acao_routes.js';
import { alinhamentoSemanaQueries, alinhamentoSemanaMutations } from './routes/alinhamento_semana_routes.js';
import { alinhamentoResultadosQueries, alinhamentoResultadosMutations } from './routes/alinhamento_resultados_routes.js';
import { alinhamentoTrimestreQueries, alinhamentoTrimestreMutations } from './routes/alinhamento_trimestre_routes.js';
import { alinhamentoSemanasQueries, alinhamentoSemanasMutations } from './routes/alinhamento_semanas_routes.js';
import { alinhamentoMesesQueries, alinhamentoMesesMutations } from './routes/alinhamento_meses_routes.js';
import { alinhamentoAnosQueries, alinhamentoAnosMutations } from './routes/alinhamento_anos_routes.js';
import { alinhamentoMetasPlannerQueries, alinhamentoMetasPlannerMutations } from './routes/alinhamento_metas_planner_routes.js';
import { alinhamentoMapaQueries } from './routes/alinhamento_mapa_routes.js';
import { alinhamentoTiposMetaQueries, alinhamentoTiposMetaMutations } from './routes/alinhamento_tipos_meta_routes.js';
import { alinhamentoZonaRevisaoQueries, alinhamentoZonaRevisaoMutations } from './routes/alinhamento_zona_revisao_routes.js';
import { alinhamentoComeceQueries, alinhamentoComeceMutations } from './routes/alinhamento_comece_routes.js';
import { alinhamentoConfigQueries, alinhamentoConfigMutations } from './routes/alinhamento_config_routes.js';
import { alinhamentoPushQueries, alinhamentoPushMutations } from './routes/alinhamento_push_routes.js';
import { spotifyQueries, spotifyMutations } from './routes/spotify_routes.js';
import { invalidarMedicoes } from './routes/alinhamento_tipos_meta_routes.js';

// ── Cache das consultas pesadas do Triforce (60 s; zerado por qualquer mutação alinhamento:/cerebro:) ──
const ALN_CACHEAVEIS = new Set([
  'alinhamento:listSemanas',
  'alinhamento:listMeses',
  'alinhamento:listAnos',
  'alinhamento:getAno',
  'alinhamento:mapaDecomposicao',
  'alinhamento:zonaRevisao',
  'alinhamento:ciclosResultados',
  'alinhamento:plannerMetas',
  'alinhamento:planner',
  'alinhamento:planejamentoTrimestral',
  'alinhamento:getTrimestreRevisao',
  'alinhamento:comeceAqui',
]);
const alnCache = new Map();
const ALN_CACHE_TTL = 60 * 1000;
const alnChave = (req, path, args) => `${path}|${req.headers.authorization || ''}|${JSON.stringify(args ?? {})}`;
function alnLimparCache(path) {
  if (!/^(alinhamento|cerebro|financeiro|aln_mind_maps):/.test(path || '')) return;
  alnCache.clear();
  invalidarMedicoes();
}
import { alinhamentoAssistenteQueries } from './routes/alinhamento_assistente_routes.js';
import { alinhamentoZonaHubQueries } from './routes/alinhamento_zonahub_routes.js';
import { alinhamentoDiasQueries, alinhamentoDiasMutations } from './routes/alinhamento_dias_routes.js';
import { alinhamentoGratidaoQueries, alinhamentoGratidaoMutations } from './routes/alinhamento_gratidao_routes.js';
import { alinhamentoCardapioQueries, alinhamentoCardapioMutations } from './routes/alinhamento_cardapio_routes.js';
import { alinhamentoCorridasQueries, alinhamentoCorridasMutations } from './routes/alinhamento_corridas_routes.js';
import { alinhamentoBemEstarQueries } from './routes/alinhamento_bemestar_routes.js';
import { purchaseOrderQueries, purchaseOrderMutations, ensurePurchaseOrderTable } from './routes/purchase_order_routes.js';
import { supplierQueries, supplierMutations, ensureSupplierTable } from './routes/supplier_routes.js';
import { chipQueries, chipMutations, ensureChipTable } from './routes/chip_routes.js';
import { platformCostsQueries, platformCostsMutations, ensurePlatformCostsTable } from './routes/platform_costs_routes.js';
import { contractQueries, contractMutations, ensureContractTable } from './routes/contract_routes.js';
import { mindMapQueries, mindMapMutations, ensureMindMapsTable } from './routes/mindmap_routes.js';
import { alinhamentoMapasMentaisQueries, alinhamentoMapasMentaisMutations } from './routes/alinhamento_mapas_mentais_routes.js';
import { fgaProductsQueries, fgaProductsMutations, ensureFgaProductsTable } from './routes/fga_products_routes.js';
import { getAppFlavorFromRequest, getBaseUrl } from './routes/convex_emu_core.js';

ensurePurchaseOrderTable().catch((err) => {
  console.error('[FGA Purchase Orders] Erro ao garantir tabela:', err.message);
});

ensureSupplierTable().catch((err) => {
  console.error('[FGA Suppliers] Erro ao garantir tabela:', err.message);
});

ensureChipTable().catch((err) => {
  console.error('[FGA Chips] Erro ao garantir tabela:', err.message);
});

ensurePlatformCostsTable().catch((err) => {
  console.error('[FGA Platform Costs] Erro ao garantir tabela:', err.message);
});

ensureContractTable().catch((err) => {
  console.error('[FGA Contracts] Erro ao garantir tabela:', err.message);
});

ensureFgaProductsTable().catch((err) => {
  console.error('[FGA Products] Erro ao garantir tabela:', err.message);
});

ensureMindMapsTable().catch((err) => {
  console.error('[FGA Mind Maps] Erro ao garantir tabela:', err.message);
});

// ── Banco de Dados: Migrações de Inicialização (Garante colunas dinâmicas) ───
(async () => {
  try {
    await barberPool.query('ALTER TABLE members ADD COLUMN IF NOT EXISTS photo_url TEXT');
    await barberPool.query('ALTER TABLE members ALTER COLUMN photo_url TYPE TEXT');
    console.log('[BarberDB] Coluna photo_url verificada/alterada para TEXT na tabela members.');
  } catch (err) {
    console.error('[BarberDB] Erro ao alterar coluna photo_url para TEXT na tabela members:', err.message);
  }

  try {
    await barberPool.query('ALTER TABLE members ADD COLUMN IF NOT EXISTS commission_percentage INTEGER DEFAULT 50');
    console.log('[BarberDB] Coluna commission_percentage verificada na tabela members.');
  } catch (err) {
    console.error('[BarberDB] Erro ao adicionar coluna commission_percentage na tabela members:', err.message);
  }

  try {
    await pool.query('ALTER TABLE ecosystem_configs ADD COLUMN IF NOT EXISTS primary_color VARCHAR(50)');
    await pool.query('ALTER TABLE ecosystem_configs ADD COLUMN IF NOT EXISTS monthly_price NUMERIC DEFAULT 0.0');
    await pool.query('ALTER TABLE ecosystem_configs ADD COLUMN IF NOT EXISTS setup_fee NUMERIC DEFAULT 0.0');
    await pool.query('ALTER TABLE ecosystem_configs ADD COLUMN IF NOT EXISTS margin_percent NUMERIC DEFAULT 0.0');
    await pool.query('ALTER TABLE ecosystem_configs ADD COLUMN IF NOT EXISTS agenda_os_features TEXT');
    await pool.query('ALTER TABLE ecosystem_configs ADD COLUMN IF NOT EXISTS grill_os_features TEXT');
    // Nome de exibição editável (ex.: infras de IA no Triforce). Nulo = usa o nome padrão do app.
    await pool.query('ALTER TABLE ecosystem_configs ADD COLUMN IF NOT EXISTS display_name VARCHAR(120)');
    // Design System das aplicações (JSON), gravado na linha da infra. Ver src/design_system.js.
    await pool.query('ALTER TABLE ecosystem_configs ADD COLUMN IF NOT EXISTS design_system TEXT');
    console.log('[MasterDB] Colunas de cor, finanças e features verificadas na tabela ecosystem_configs.');
  } catch (err) {
    console.error('[MasterDB] Erro ao adicionar colunas de personalização na tabela ecosystem_configs:', err.message);
  }

  try {
    await pool.query('ALTER TABLE gt_clients ADD COLUMN IF NOT EXISTS photo_url TEXT');
    console.log('[MasterDB] Coluna photo_url verificada na tabela gt_clients.');
  } catch (err) {
    console.error('[MasterDB] Erro ao adicionar coluna photo_url na tabela gt_clients:', err.message);
  }

  try {
    await pool.query('ALTER TABLE auth_users ADD COLUMN IF NOT EXISTS photo_url TEXT');
    await pool.query('ALTER TABLE auth_users ADD COLUMN IF NOT EXISTS name VARCHAR(255)');
    await pool.query('ALTER TABLE auth_users ADD COLUMN IF NOT EXISTS phone VARCHAR(50)');
    console.log('[MasterDB] Colunas photo_url/name/phone verificadas na tabela auth_users.');
  } catch (err) {
    console.error('[MasterDB] Erro ao adicionar colunas de perfil na tabela auth_users:', err.message);
  }

  try {
    await pool.query("ALTER TABLE auth_users ADD COLUMN IF NOT EXISTS agenda_os_plan VARCHAR(50) DEFAULT 'AgendaOsPlan.appointmentsOnly'");
    await pool.query("ALTER TABLE auth_users ALTER COLUMN agenda_os_plan SET DEFAULT 'AgendaOsPlan.appointmentsOnly'");
    console.log('[MasterDB] Coluna agenda_os_plan verificada na tabela auth_users.');
  } catch (err) {
    console.error('[MasterDB] Erro ao adicionar coluna agenda_os_plan na tabela auth_users:', err.message);
  }

  try {
    await pool.query("ALTER TABLE auth_users ADD COLUMN IF NOT EXISTS grill_os_plan VARCHAR(50) DEFAULT 'GrillOsPlan.pdvOnly'");
    await pool.query("ALTER TABLE auth_users ALTER COLUMN grill_os_plan SET DEFAULT 'GrillOsPlan.pdvOnly'");
    await pool.query("ALTER TABLE auth_users ADD COLUMN IF NOT EXISTS grill_os_paid_until TIMESTAMP DEFAULT (NOW() + INTERVAL '7 days')");
    console.log('[MasterDB] Colunas grill_os_plan e grill_os_paid_until verificadas na tabela auth_users.');
  } catch (err) {
    console.error('[MasterDB] Erro ao adicionar colunas grill_os_plan/grill_os_paid_until:', err.message);
  }

  try {
    await pool.query("ALTER TABLE auth_users ADD COLUMN IF NOT EXISTS agenda_os_paid_until TIMESTAMP DEFAULT (NOW() + INTERVAL '7 days')");
    console.log('[MasterDB] Coluna agenda_os_paid_until verificada na tabela auth_users.');
    await pool.query(
      `UPDATE auth_users 
       SET agenda_os_paid_until = NOW() - INTERVAL '1 day' 
       WHERE email = 'douglas@flowos.com'`
    );
    console.log('[MasterDB] Expiração de teste para douglas@flowos.com aplicada.');
  } catch (err) {
    console.error('[MasterDB] Erro ao adicionar coluna agenda_os_paid_until na tabela auth_users:', err.message);
  }

  try {
    await pool.query('ALTER TABLE gt_expenses ADD COLUMN IF NOT EXISTS metric VARCHAR(50) DEFAULT \'cac\'');
    console.log('[MasterDB] Coluna metric verificada na tabela gt_expenses.');
  } catch (err) {
    console.error('[MasterDB] Erro ao adicionar coluna metric na tabela gt_expenses:', err.message);
  }

  try {
    await pool.query('ALTER TABLE gt_invoices ADD COLUMN IF NOT EXISTS due_date TIMESTAMP');
    await pool.query("ALTER TABLE gt_invoices ADD COLUMN IF NOT EXISTS invoice_type VARCHAR(50) DEFAULT 'monthly'");
    await pool.query('ALTER TABLE gt_invoices ADD COLUMN IF NOT EXISTS is_first_invoice BOOLEAN DEFAULT FALSE');
    await pool.query('UPDATE gt_invoices SET due_date = created_at + INTERVAL \'30 days\' WHERE due_date IS NULL');
    console.log('[MasterDB] Colunas de faturamento automático verificadas na tabela gt_invoices.');
  } catch (err) {
    console.error('[MasterDB] Erro ao adicionar colunas de faturamento automático:', err.message);
  }

  try {
    await pool.query(`ALTER TABLE gt_trackers ADD COLUMN IF NOT EXISTS lifecycle_status VARCHAR(30) DEFAULT 'instalado'`);
    console.log('[MasterDB] Coluna lifecycle_status verificada na tabela gt_trackers.');
  } catch (err) {
    console.error('[MasterDB] Erro ao adicionar coluna lifecycle_status na tabela gt_trackers:', err.message);
  }

  try {
    await fitflowPool.query('ALTER TABLE fit_event_registrations ADD COLUMN IF NOT EXISTS belt VARCHAR(50)');
    await fitflowPool.query('ALTER TABLE fit_event_registrations ADD COLUMN IF NOT EXISTS academy VARCHAR(100)');
    await fitflowPool.query('ALTER TABLE fit_event_registrations ADD COLUMN IF NOT EXISTS weight VARCHAR(50)');
    await fitflowPool.query('ALTER TABLE fit_event_registrations ADD COLUMN IF NOT EXISTS modality VARCHAR(100)');
    await fitflowPool.query('ALTER TABLE fit_event_registrations ADD COLUMN IF NOT EXISTS gender VARCHAR(20)');
    await fitflowPool.query('ALTER TABLE fit_event_registrations ADD COLUMN IF NOT EXISTS notes TEXT');
    await fitflowPool.query('ALTER TABLE fit_event_registrations ADD COLUMN IF NOT EXISTS payment_id UUID');
    console.log('[FitFlowDB] Colunas de inscrição verificadas na tabela fit_event_registrations.');
  } catch (err) {
    console.error('[FitFlowDB] Erro ao adicionar colunas de inscrição na tabela fit_event_registrations:', err.message);
  }

  try {
    await ensureGrillSyncSchema();
    console.log('[GrillDB] Schema de sync offline verificado.');
  } catch (err) {
    console.error('[GrillDB] Erro ao verificar schema de sync offline:', err.message);
  }

  try {
    await pool.query(`
      CREATE TABLE IF NOT EXISTS gt_social_profiles (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        platform VARCHAR(40) NOT NULL DEFAULT 'instagram',
        handle VARCHAR(120) NOT NULL,
        display_name VARCHAR(200),
        avatar_url TEXT,
        bio TEXT,
        followers_count INTEGER NOT NULL DEFAULT 0,
        following_count INTEGER NOT NULL DEFAULT 0,
        notes TEXT,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      )
    `);
    await pool.query(`
      CREATE TABLE IF NOT EXISTS gt_social_posts (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        profile_id UUID NOT NULL REFERENCES gt_social_profiles(id) ON DELETE CASCADE,
        title VARCHAR(300),
        caption TEXT,
        image_url TEXT,
        prompt TEXT,
        status VARCHAR(30) NOT NULL DEFAULT 'draft',
        published_at TIMESTAMPTZ,
        permalink TEXT,
        external_id VARCHAR(200),
        likes INTEGER NOT NULL DEFAULT 0,
        comments INTEGER NOT NULL DEFAULT 0,
        reach INTEGER NOT NULL DEFAULT 0,
        saves INTEGER NOT NULL DEFAULT 0,
        shares INTEGER NOT NULL DEFAULT 0,
        stats_updated_at TIMESTAMPTZ,
        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      )
    `);
    await pool.query(`
      CREATE INDEX IF NOT EXISTS idx_gt_social_posts_profile
      ON gt_social_posts(profile_id, created_at DESC)
    `);
    await pool.query(`
      CREATE TABLE IF NOT EXISTS gt_social_stat_snapshots (
        id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
        profile_id UUID REFERENCES gt_social_profiles(id) ON DELETE CASCADE,
        post_id UUID REFERENCES gt_social_posts(id) ON DELETE CASCADE,
        captured_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
        followers INTEGER,
        likes INTEGER,
        comments INTEGER,
        reach INTEGER,
        saves INTEGER,
        shares INTEGER
      )
    `);
    await pool.query(`
      CREATE INDEX IF NOT EXISTS idx_gt_social_snapshots_profile
      ON gt_social_stat_snapshots(profile_id, captured_at DESC)
    `);
    await pool.query(`
      CREATE INDEX IF NOT EXISTS idx_gt_social_snapshots_post
      ON gt_social_stat_snapshots(post_id, captured_at DESC)
    `);
    console.log('[MasterDB] Tabelas gt_social_* verificadas.');
  } catch (err) {
    console.error('[MasterDB] Erro ao verificar tabelas gt_social_*:', err.message);
  }

  try {
    await ensureSitesDaySchema();
    console.log('[MasterDB] Tabela gt_sites_day verificada.');
  } catch (err) {
    console.error('[MasterDB] Erro ao verificar gt_sites_day:', err.message);
  }

  try {
    await ensureMarketingLinksSchema();
    console.log('[MasterDB] Tabela gt_marketing_links verificada.');
  } catch (err) {
    console.error('[MasterDB] Erro ao verificar gt_marketing_links:', err.message);
  }

  try {
    await ensureDiarySchema();
    console.log('[MasterDB] Tabela gt_diary_entries verificada.');
  } catch (err) {
    console.error('[MasterDB] Erro ao verificar gt_diary_entries:', err.message);
  }
})();

const router = express.Router();

// Combine all queries, mutations, and actions
const queryHandlers = {
  ...mentorQueries,
  ...grillQueries,
  ...grillPdvQueries,
  ...grillSyncQueries,
  ...barberQueries,
  ...billingQueries,
  ...trackerQueries,
  ...leadsQueries,
  ...socialQueries,
  ...sitesQueries,
  ...diaryQueries,
  ...marketingLinksQueries,
  ...fitflowQueries,
  ...communicationsQueries,
  ...autoflowQueries,
  ...corretorQueries,
  ...imobQueries,
  ...financeiroQueries,
  ...cerebroQueries,
  ...cerebroCursosQueries,
  ...cerebroComunidadesQueries,
  ...cerebroConhecimentoQueries,
  ...cerebroAcervoQueries,
  ...cerebroCadernosQueries,
  ...cerebroAprendizadoQueries,
  ...cerebroHierarquiaQueries,
  ...cerebroCamadasQueries,
  ...cerebroPclrQueries,
  ...cerebroZonaQueries,
  ...alinhamentoQueries,
  ...alinhamentoBusinessQueries,
  ...infraSiteQueries,
  ...alinhamentoIdentidadeQueries,
  ...alinhamentoPilarQueries,
  ...alinhamentoProjetoQueries,
  ...alinhamentoTarefaQueries,
  ...alinhamentoTriforceQueries,
  ...alinhamentoVidaQueries,
  ...alinhamentoZonaQueries,
  ...alinhamentoValoresQueries,
  ...alinhamentoYinYangQueries,
  ...alinhamentoIdForcaQueries,
  ...alinhamentoViQueries,
  ...alinhamentoCapsulasQueries,
  ...spotifyQueries,
  ...alinhamentoForcasQueries,
  ...alinhamentoSignificadoQueries,
  ...alinhamentoRitualQueries,
  ...alinhamentoHabvalQueries,
  ...alinhamentoPlanosQueries,
  ...alinhamentoPlannerQueries,
  ...alinhamentoAcaoQueries,
  ...alinhamentoSemanaQueries,
  ...alinhamentoResultadosQueries,
  ...alinhamentoTrimestreQueries,
  ...alinhamentoSemanasQueries,
  ...alinhamentoMesesQueries,
  ...alinhamentoAnosQueries,
  ...alinhamentoMetasPlannerQueries,
  ...alinhamentoMapaQueries,
  ...alinhamentoTiposMetaQueries,
  ...alinhamentoZonaRevisaoQueries,
  ...alinhamentoComeceQueries,
  ...alinhamentoConfigQueries,
  ...alinhamentoPushQueries,
  ...alinhamentoAssistenteQueries,
  ...alinhamentoZonaHubQueries,
  ...alinhamentoDiasQueries,
  ...alinhamentoGratidaoQueries,
  ...alinhamentoCardapioQueries,
  ...alinhamentoCorridasQueries,
  ...alinhamentoBemEstarQueries,
  ...purchaseOrderQueries,
  ...supplierQueries,
  ...chipQueries,
  ...platformCostsQueries,
  ...contractQueries,
  ...mindMapQueries,
  ...alinhamentoMapasMentaisQueries,
  ...fgaProductsQueries,

  'api:getUserContext': async (req, args) => {
    const appFlavor = getAppFlavorFromRequest(req);
    if (appFlavor === 'fitflow') {
      return fitflowQueries['api:getUserContext'](req, args);
    }
    if (appFlavor === 'grillflow') {
      return grillQueries['grill:getUserContext'](req, args);
    }
    if (appFlavor === 'autoflow') {
      return autoflowQueries['api:getUserContext'](req, args);
    }
    if (appFlavor === 'financeiro') {
      return financeiroQueries['financeiro:getUserContext'](req, args);
    }
    if (appFlavor === 'cerebro') {
      return cerebroQueries['cerebro:getUserContext'](req, args);
    }
    if (appFlavor === 'alinhamento') {
      return alinhamentoQueries['alinhamento:getUserContext'](req, args);
    }
    return barberQueries['api:getUserContext'](req, args);
  },

  'files:getUrl': async (req, args) => {
    const { storageId } = args;
    if (!storageId) return null;
    const baseUrl = getBaseUrl(req);
    return `${baseUrl}/uploads/${storageId}`;
  }
};

const mutationHandlers = {
  ...mentorMutations,
  ...grillMutations,
  ...grillPdvMutations,
  ...grillSyncMutations,
  ...barberMutations,
  ...billingMutations,
  ...trackerMutations,
  ...leadsMutations,
  ...socialMutations,
  ...sitesMutations,
  ...diaryMutations,
  ...marketingLinksMutations,
  ...fitflowMutations,
  ...communicationsMutations,
  ...autoflowMutations,
  ...corretorMutations,
  ...imobMutations,
  ...financeiroMutations,
  ...cerebroMutations,
  ...cerebroCursosMutations,
  ...cerebroComunidadesMutations,
  ...cerebroConhecimentoMutations,
  ...cerebroAcervoMutations,
  ...cerebroCadernosMutations,
  ...cerebroAprendizadoMutations,
  ...cerebroHierarquiaMutations,
  ...cerebroCamadasMutations,
  ...cerebroPclrMutations,
  ...alinhamentoMutations,
  ...alinhamentoBusinessMutations,
  ...infraSiteMutations,
  ...alinhamentoIdentidadeMutations,
  ...alinhamentoPilarMutations,
  ...alinhamentoProjetoMutations,
  ...alinhamentoTarefaMutations,
  ...alinhamentoTriforceMutations,
  ...alinhamentoVidaMutations,
  ...alinhamentoZonaMutations,
  ...alinhamentoValoresMutations,
  ...alinhamentoIdForcaMutations,
  ...spotifyMutations,
  ...alinhamentoViMutations,
  ...alinhamentoCapsulasMutations,
  ...alinhamentoForcasMutations,
  ...alinhamentoSignificadoMutations,
  ...alinhamentoRitualMutations,
  ...alinhamentoHabvalMutations,
  ...alinhamentoPlanosMutations,
  ...alinhamentoPlannerMutations,
  ...alinhamentoAcaoMutations,
  ...alinhamentoSemanaMutations,
  ...alinhamentoResultadosMutations,
  ...alinhamentoTrimestreMutations,
  ...alinhamentoSemanasMutations,
  ...alinhamentoMesesMutations,
  ...alinhamentoAnosMutations,
  ...alinhamentoMetasPlannerMutations,
  ...alinhamentoTiposMetaMutations,
  ...alinhamentoZonaRevisaoMutations,
  ...alinhamentoComeceMutations,
  ...alinhamentoConfigMutations,
  ...alinhamentoPushMutations,
  ...alinhamentoDiasMutations,
  ...alinhamentoGratidaoMutations,
  ...alinhamentoCardapioMutations,
  ...alinhamentoCorridasMutations,
  ...purchaseOrderMutations,
  ...supplierMutations,
  ...chipMutations,
  ...platformCostsMutations,
  ...contractMutations,
  ...mindMapMutations,
  ...alinhamentoMapasMentaisMutations,
  ...fgaProductsMutations,

  'auth:generateUploadUrl': async (req, args) => {
    return buildUploadUrl(req, getBaseUrl(req));
  }
};

const actionHandlers = {
  ...mentorActions,
  ...alinhamentoBusinessActions,
  ...grillActions,
  ...fitflowActions,
  ...communicationsActions,
  ...autoflowActions
};

// ── 1. ROTA DE QUERIES ────────────────────────────────────────────────────────
router.post('/query', async (req, res) => {
  const { path, args } = req.body;
  console.log(`[Convex Emu] Query: ${path}`, /^(communications|ai):|^cts:.*Vzaps|^alinhamento:(listBusinessMarkets|saveBusinessMarket|linkBusinessMarket|removeBusinessMarket|getCompanyMap|saveCompanyProfile|saveCompanyProcess|getOpportunityMatrix|saveOpportunity|importCompanyOpportunities)$/.test(path) ? '[redacted]' : args);

  try {
    if (queryHandlers[path]) {
      await assertAccess(req, path);
      const cacheavel = ALN_CACHEAVEIS.has(path);
      const chave = cacheavel ? alnChave(req, path, args) : null;
      const hit = cacheavel ? alnCache.get(chave) : null;
      if (hit && Date.now() - hit.t < ALN_CACHE_TTL) return res.json({ status: 'success', value: hit.value });
      const value = await queryHandlers[path](req, args);
      if (cacheavel) {
        if (alnCache.size > 500) alnCache.clear();
        alnCache.set(chave, { t: Date.now(), value });
      }
      return res.json({ status: 'success', value });
    } else {
      console.warn(`[Convex Emu] Query não encontrada: ${path}`);
      return res.status(404).json({ status: 'error', errorMessage: `Query não encontrada: ${path}` });
    }
  } catch (err) {
    const status = err.statusCode || 500;
    console.error(`[Convex Emu Error] Query ${path} (${status}):`, err.message);
    return res.status(status).json({ status: 'error', errorMessage: err.message });
  }
});

// ── 2. ROTA DE MUTATIONS ──────────────────────────────────────────────────────
router.post('/mutation', async (req, res) => {
  const { path, args } = req.body;
  console.log(`[Convex Emu] Mutation: ${path}`, /^(communications|ai):|^cts:.*Vzaps|^alinhamento:(listBusinessMarkets|saveBusinessMarket|linkBusinessMarket|removeBusinessMarket|getCompanyMap|saveCompanyProfile|saveCompanyProcess|getOpportunityMatrix|saveOpportunity|importCompanyOpportunities)$/.test(path) ? '[redacted]' : args);

  try {
    if (mutationHandlers[path]) {
      await assertAccess(req, path);
      const value = await runClientMutation(req, path, args, mutationHandlers[path]);
      alnLimparCache(path);
      return res.json({ status: 'success', value });
    } else {
      console.warn(`[Convex Emu] Mutation não encontrada: ${path}`);
      return res.status(404).json({ status: 'error', errorMessage: `Mutation não encontrada: ${path}` });
    }
  } catch (err) {
    const status = err.statusCode || 500;
    console.error(`[Convex Emu Error] Mutation ${path} (${status}):`, err.message);
    return res.status(status).json({ status: 'error', errorMessage: err.message });
  }
});

// ── 3. ROTA DE ACTIONS ────────────────────────────────────────────────────────
router.post('/action', async (req, res) => {
  const { path, args } = req.body;
  console.log(`[Convex Emu] Action: ${path}`, /^(communications|ai):/.test(path) ? '[redacted]' : args);

  try {
    if (actionHandlers[path]) {
      await assertAccess(req, path);
      const value = await actionHandlers[path](req, args);
      alnLimparCache(path);
      return res.json({ status: 'success', value });
    } else {
      console.warn(`[Convex Emu] Action não encontrada: ${path}`);
      return res.json({ status: 'success', value: {} });
    }
  } catch (err) {
    const status = err.statusCode || 500;
    console.error(`[Convex Emu Error] Action ${path} (${status}):`, err.message);
    return res.status(status).json({ status: 'error', errorMessage: err.message });
  }
});

// ── 4. ROTAS DIRETAS GET/POST PARA ATALHOS NATIVOS DO IPHONE (SEM ABRIR APPS) ──
router.all('/triforce/agua', async (req, res) => {
  try {
    const args = { ...(req.query || {}), ...(req.body || {}) };
    const result = await mutationHandlers['alinhamento:widgetAguaRapido'](req, args);
    alnLimparCache('alinhamento:widgetAguaRapido');
    if (String(args.format || '').toLowerCase() === 'json') {
      return res.json(result);
    }
    return res.type('text/plain; charset=utf-8').send(result.mensagem || '💧 Água registrada!');
  } catch (err) {
    const status = err.statusCode || 500;
    return res.status(status).type('text/plain; charset=utf-8').send(`⚠️ ${err.message}`);
  }
});

router.all('/triforce/habito', async (req, res) => {
  try {
    const args = { ...(req.query || {}), ...(req.body || {}) };
    const result = await mutationHandlers['alinhamento:widgetCheckinHabito'](req, args);
    alnLimparCache('alinhamento:widgetCheckinHabito');
    if (String(args.format || '').toLowerCase() === 'json') {
      return res.json(result);
    }
    return res.type('text/plain; charset=utf-8').send(result.mensagem || '✅ Hábito registrado!');
  } catch (err) {
    const status = err.statusCode || 500;
    return res.status(status).type('text/plain; charset=utf-8').send(`⚠️ ${err.message}`);
  }
});

router.all('/triforce/leitura', async (req, res) => {
  try {
    const args = { ...(req.query || {}), ...(req.body || {}) };
    const result = await mutationHandlers['alinhamento:widgetRegistrarLeitura'](req, args);
    alnLimparCache('alinhamento:widgetRegistrarLeitura');
    if (String(args.format || '').toLowerCase() === 'json') {
      return res.json(result);
    }
    return res.type('text/plain; charset=utf-8').send(result.mensagem || '📖 Leitura registrada!');
  } catch (err) {
    const status = err.statusCode || 500;
    return res.status(status).type('text/plain; charset=utf-8').send(`⚠️ ${err.message}`);
  }
});

// Rota de upload emulado para simular o Convex Storage
// Limite 25 MB (Nginx aceita 350 MB): fotos de celulares atuais passam de 10 MB sem compressão.
router.post('/convex_upload', express.raw({ type: '*/*', limit: '25mb' }), async (req, res) => {
  try {
    const bytes = req.body;
    if (!Buffer.isBuffer(bytes) || bytes.length === 0) {
      return res.status(400).json({ error: 'Nenhum dado enviado' });
    }

    const randomHex = crypto.randomBytes(16).toString('hex');
    const extension = resolveUploadExtension(bytes, req.headers['content-type'], hasValidUploadGrant(req));
    if (!extension) {
      return res.status(415).json({ error: 'Tipo de arquivo não permitido' });
    }
    const filename = `upload_${Date.now()}_${randomHex}.${extension}`;

    const uploadDir = 'public/uploads';
    if (!fs.existsSync(uploadDir)) {
      fs.mkdirSync(uploadDir, { recursive: true });
    }

    const filePath = `${uploadDir}/${filename}`;
    fs.writeFileSync(filePath, bytes);

    console.log(`[Convex Emu] Arquivo salvo localmente: ${filePath}`);
    return res.json({ storageId: filename });
  } catch (err) {
    console.error('[Convex Emu] Erro no upload:', err.message);
    return res.status(500).json({ error: err.message });
  }
});

export default router;
