import 'dart:convert';
import 'business.dart';
import 'business_market.dart';

/// Modelo de dados completo e unificado de um Playbook de Nicho AI-First (GrowthAI Playbook).
/// Suporta carregamento direto de arquivos JSON de playbook e sincronização com o sistema FlowOS
/// (cruzando [MarketNiche], [BizInfra] e [BizOffer]).
class PlaybookData {
  final String app;
  final int version;
  final String salvoEm;
  final Map<String, dynamic> rawRespostas;

  PlaybookData({
    this.app = 'growthai-playbook',
    this.version = 1,
    String? salvoEm,
    Map<String, dynamic>? respostas,
  })  : salvoEm = salvoEm ?? DateTime.now().toIso8601String(),
        rawRespostas = respostas != null ? Map<String, dynamic>.from(respostas) : {};

  // --- Helpers de Leitura ---
  String _s(String k, [String fallback = '']) =>
      (rawRespostas[k] ?? fallback).toString().trim();

  int _int(String k, [int fallback = 0]) {
    final v = rawRespostas[k];
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v.trim()) ?? fallback;
    return fallback;
  }

  bool _bool(String k, [bool fallback = false]) {
    final v = rawRespostas[k];
    if (v is bool) return v;
    if (v is String) return v.toLowerCase() == 'true' || v == '1' || v.toLowerCase() == 'sim';
    return fallback;
  }

  // --- Capa & Identificação ---
  String get nomeNicho => _s('n_nicho', _s('m01', 'Clínicas Odontológicas'));
  String get atlasMarket => _s('atlas_market', 'saude');
  String get atlasNiche => _s('atlas_niche', 'clinicas-odontologicas');

  // --- 01 Pesquisa de Mercado: Hipóteses ---
  String get hip1 => _s('m01', nomeNicho);
  String get hip2 => _s('m02', 'Seu nicho 2');
  String get hip3 => _s('m03', 'Seu nicho 3');
  String get hip4 => _s('m04', 'Seu nicho 4');
  String get hip5 => _s('m05', 'Seu nicho 5');

  // --- 01 Pesquisa de Mercado: Market Data ---
  String get cidadeFoco => _s('md_cidade', '');
  String get mdNumEmpresas => _s('md_0_1', '25 a 40 consultórios/clínicas');
  String get mdCrescimento => _s('md_1_1', '+6% a +9% a.a.');
  String get mdReceitaMedia => _s('md_2_1', 'R\$ 360 mil a R\$ 1,2 mi');
  String get mdTicketMedio => _s('md_3_1', 'R\$ 150–300 (avaliação)\nR\$ 2,5–4 mil (implante)');
  String get mdLtv => _s('md_4_1', 'R\$ 3.000 a R\$ 8.000');
  String get mdFacilidadeEncontrar => _s('md_5_1', '5');
  String get mdFacilidadeReunioes => _s('md_6_1', '4');
  String get mdPotencialEconomico => _s('md_7_1', '5');

  // --- 01 Pesquisa de Mercado: Money Gap ---
  String get mgOndeDinheiroPerdido => _s('mg1');
  String get mgComoGeramClientes => _s('mg2');
  String get mgPerdaOportunidade => _s('mg3');
  String get mgProcessosManuais => _s('mg4');
  String get mgOndeLeadsEscapam => _s('mg5');
  String get mgProblemaRepetido => _s('mg6');
  String get mgProblemaMaisCaro => _s('mg7');

  // --- 02 Escolha do Nicho: Niche Score (10 Critérios) ---
  int get scMercadoGrande => _int('sc_0', 5);
  int get scMercadoCrescendo => _int('sc_1', 3);
  int get scCapacidadeFinanceira => _int('sc_2', 5);
  int get scDorFrequente => _int('sc_3', 5);
  int get scDorRelevante => _int('sc_4', 5);
  int get scFacilEncontrar => _int('sc_5', 5);
  int get scFacilReunioes => _int('sc_6', 4);
  int get scValorMensuravel => _int('sc_7', 5);
  int get scIaFechaGap => _int('sc_8', 5);
  int get scPotencialRecorrencia => _int('sc_9', 5);

  int get totalNicheScore =>
      scMercadoGrande +
      scMercadoCrescendo +
      scCapacidadeFinanceira +
      scDorFrequente +
      scDorRelevante +
      scFacilEncontrar +
      scFacilReunioes +
      scValorMensuravel +
      scIaFechaGap +
      scPotencialRecorrencia;

  // --- 02 Escolha do Nicho: Decisão, ICP & Por que agora ---
  String get icpDetalhado => _s('n_icp');
  String get porQueEsteMercado => _s('n_pq1');
  String get porQueAgora => _s('n_pq2');

  // --- 03 Gap Analysis ---
  String get gapProblema => _s('g_p1');
  String get gapMomento => _s('g_p2');
  String get gapPerda => _s('g_p3');
  String get gapTentativaAtual => _s('g_p4');
  String get gapPorQueInsuficiente => _s('g_p5');

  String get oldWayMetodo => _s('g_ow1');
  String get oldWayIneficiencia => _s('g_ow2');
  String get oldWayImpactoFinanceiro => _s('g_ow3');

  String get chainOrdem1 => _s('g_c1');
  String get chainOrdem2 => _s('g_c2');
  String get chainOrdem3 => _s('g_c3');

  String get proofDadoBenchmark => _s('g_pv1');
  String get proofCasoExemplo => _s('g_pv2');
  String get proofEvidenciaMercado => _s('g_pv3');

  // --- 04 AI Growth Infrastructure ---
  String get tfInput => _s('tf1');
  String get tfIntelligence => _s('tf2');
  String get tfAutomation => _s('tf3');
  String get tfAction => _s('tf4');
  String get tfOutput => _s('tf5');

  String get aiPapelEspecifico => _s('ai1');
  String get aiAcaoAutomatizada => _s('ai2');
  String get aiPorQueSuperior => _s('ai3');
  String get aiValidado => _s('ai_val', 'Não');
  String get aiCaseOuEvidencia => _s('ai_case', 'Não');

  bool get tsCrm => _bool('ts1', true);
  bool get tsAiAgent => _bool('ts2', true);
  bool get tsAutomation => _bool('ts3', true);
  bool get tsDataKnowledge => _bool('ts4', true);
  bool get tsIntegrations => _bool('ts5', true);
  bool get tsReporting => _bool('ts6', true);

  String get tsCrmDesc => _s('ts1_desc', 'Supabase / CRM Próprio + Google Calendar / Clinicorp');
  String get tsAiAgentDesc => _s('ts2_desc', 'OpenAI GPT-4o-mini + Whisper (Áudio)');
  String get tsAutomationDesc => _s('ts3_desc', 'n8n (Self-hosted em VPS)');
  String get tsDataKnowledgeDesc => _s('ts4_desc', 'PostgreSQL + pgvector (RAG Odontológico)');
  String get tsIntegrationsDesc => _s('ts5_desc', 'Evolution API / Z-API (WhatsApp) + Webhooks');
  String get tsReportingDesc => _s('ts6_desc', 'Relatório Executivo Automatizado via WhatsApp');

  // --- 05 Produtização & Replicabilidade ---
  bool get caCrmStructure => _bool('ca1', true);
  bool get caWorkflows => _bool('ca2', true);
  bool get caAutomations => _bool('ca3', true);
  bool get caPromptMaster => _bool('ca4', true);
  bool get caAiAgent => _bool('ca5', true);
  bool get caKnowledgeBase => _bool('ca6', true);
  bool get caTemplates => _bool('ca7', true);
  bool get caBaseIntegrations => _bool('ca8', true);
  bool get caDashboardReporting => _bool('ca9', true);
  bool get caSopsChecklists => _bool('ca10', true);
  String get caOutro => _s('ca_o');

  String get cvVariavel1 => _s('cv1', 'Identidade e tom da clínica');
  String get cvVariavel2 => _s('cv2', 'Catálogo comercial');
  String get cvVariavel3 => _s('cv3', 'Fonte dos orçamentos');
  String get cvVariavel4 => _s('cv4', 'Regras de passagem para humano e agenda');

  String get productizationPct => _s('pt', '80%');
  String get productizationImpediments => _s('pt_q');

  // --- 06 Mecanismo Único ---
  String get nomeMecanismoFinal => _s('nm_final', 'OdontoFlow OS™');
  String get nomeMec1 => _s('nm1', 'OdontoFlow OS™');
  String get nomeMec2 => _s('nm2', 'Protocolo Cadeira Ativa™');
  String get nomeMec3 => _s('nm3', 'Dental Recovery Engine™');
  String get nomeMec4 => _s('nm4', 'Protocolo Recall 360™');
  String get nomeMec5 => _s('nm5', 'OdontoConversion System™');

  String get whyDiffNovo => _s('wd1');
  String get whyDiffDificilComparar => _s('wd2');
  String get whyDiffPorQueComprar => _s('wd3');

  String get oneLinerMecanismo => _s('ol1', nomeMecanismoFinal);
  String get oneLinerOQue => _s('ol2', 'agentes conversacionais com inteligência de objeções no WhatsApp');
  String get oneLinerInput => _s('ol3', 'orçamentos parados e pacientes hesitantes');
  String get oneLinerResultado => _s('ol4', 'tratamentos fechados e cadeiras ocupadas');
  String get oneLinerMetodoAntigo => _s('ol5', 'secretárias sobrecarregadas lembrarem de cobrar retorno.');

  // --- 07 Oferta ---
  String get promessaNicho => _s('pr1', nomeNicho);
  String get promessaResultado => _s('pr2', 'recuperarem de R\$ 10.000 a R\$ 30.000/mês em orçamentos de alto valor e reduzirem o no-show para menos de 10%');
  String get promessaMecanismo => _s('pr3', nomeMecanismoFinal);
  String get promessaMetodoAntigo {
    var raw = _s('pr4', 'contratar mais recepcionistas CLT ou aumentar um único centavo em tráfego pago');
    raw = raw.trim();
    if (raw.toLowerCase().startsWith('sem depender de ')) {
      raw = raw.substring('sem depender de '.length).trim();
    }
    if (raw.toLowerCase().startsWith('precisar ')) {
      raw = raw.substring('precisar '.length).trim();
    }
    return raw;
  }

  String get valueProblema => _s('ve1');
  String get valueResultado => _s('ve2');
  String get valueImpactoFinanceiro => _s('ve3');
  String get valuePorQueAgora => _s('ve4');

  String get wgDeliverable1 => _s('wg1');
  String get wgDeliverable2 => _s('wg2');
  String get wgDeliverable3 => _s('wg3');
  String get wgDeliverable4 => _s('wg4');
  String get wgDeliverable5 => _s('wg5');

  String get monSetupFee => _s('mo_setup', 'R\$ 3.000,00 (ou 2x de R\$ 1.650 no cartão)');
  String get monFulfillmentCost => _s('mo_ful', '~R\$ 120,00 a R\$ 150,00/mês por clínica');
  String get monRetainer => _s('mo_ret', 'R\$ 1.200,00/mês (no débito recorrente/pix)');
  String get monGrossMargin => _s('mo_mrg', '~88% a 90%');
  String get monTargetCac => _s('mo_cac', 'R\$ 200,00 a R\$ 400,00');

  String get roiBreakeven => _s('roi1', '1');
  String get roiNewClientValue => _s('roi2');
  String get roiProblemValue => _s('roi3');
  String get roiWhyObvious => _s('roi4');
  String get offerGuarantee => _s('guarantee', '30 dias de acompanhamento garantido ou suporte integral até o primeiro retorno comprovado.');

  // --- Planos de Entrega (DIY / DWY / DFY) ---
  List<Map<String, dynamic>> get plans {
    final raw = rawRespostas['plans_json'];
    if (raw is List) {
      return raw.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
    }
    if (raw is String && raw.trim().startsWith('[')) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          return decoded.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
        }
      } catch (_) {}
    }
    return [
      {
        'model': 'DIY',
        'name': 'Do It Yourself (Autonomia)',
        'headline': 'Plataforma FlowOS + Templates de automação e prompts para sua equipe operar.',
        'setup_price': 997.0,
        'monthly_price': 497.0,
        'bullets': ['Acesso à plataforma', 'Templates de cadência', 'Prompts mestre'],
      },
      {
        'model': 'DWY',
        'name': 'Done With You (Co-pilotagem)',
        'headline': 'Setup acompanhado e treinamento prático da equipe de atendimento.',
        'setup_price': 2500.0,
        'monthly_price': 997.0,
        'bullets': ['Setup assistido', 'Treinamento de vendas', 'Acompanhamento quinzenal'],
      },
      {
        'model': 'DFY',
        'name': 'Done For You (Chave na Mão)',
        'headline': 'Construção, calibração de agentes de IA e operação completa focada em receita.',
        'setup_price': numSetup,
        'monthly_price': numMrr,
        'bullets': ['Agente de IA customizado', 'Recuperação ativa de orçamentos', 'Dashboard em tempo real'],
      },
    ];
  }

  // --- 08 The R$100K/Mês Model ---
  String get kSetup => _s('k_setup', '3000');
  String get kMrr => _s('k_mrr', '1200');
  String get kNovosClientes => _s('k_novos', '2');
  String get kRecorrentes => _s('k_rec', '15');

  double get numSetup => double.tryParse(kSetup.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 3000.0;
  double get numMrr => double.tryParse(kMrr.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 1200.0;
  int get numNovos => int.tryParse(kNovosClientes.replaceAll(RegExp(r'[^0-9]'), '')) ?? 2;
  int get numRecorrentes => int.tryParse(kRecorrentes.replaceAll(RegExp(r'[^0-9]'), '')) ?? 15;

  double get totalSetupCenario => numNovos * numSetup;
  double get totalMrrCenario => numRecorrentes * numMrr;
  double get totalReceitaCenario => totalSetupCenario + totalMrrCenario;
  double get pctMeta100k => (totalReceitaCenario / 100000.0) * 100.0;

  // --- Decisão Final: Blueprint 9 Pilares ---
  String get finalNicho => _s('f_nicho', nomeNicho);
  String get finalIcp => _s('f_icp', icpDetalhado);
  String get finalProblema => _s('f_prob', gapProblema);
  String get finalInfra => _s('f_infra', 'FlowOS CRM + Motor de automação de cadência (D+1 a D+30) + Conexão WhatsApp + Agente de IA com classificação de objeções e guarda-corpo de compliance (CFO) + Dashboard em tempo real de R\$ recuperados.');
  String get finalMecanismo => _s('f_mec', nomeMecanismoFinal);
  String get finalPromessa => _s('f_prom', 'Nós ajudamos $promessaNicho a $promessaResultado por meio do $promessaMecanismo sem depender de $promessaMetodoAntigo');
  String get finalSetup => _s('f_setup', kSetup);
  String get finalMrr => _s('f_mrr', kMrr);
  String get finalMeta => _s('f_meta', 'Meta de clientes: 20 a 25 clínicas na fase regional (R\$ 24K a R\$ 30K de MRR líquido) → expansão estadual para 70 a 80 clínicas para atingir a meta de R\$ 100K/mês.');

  // --- The AI-First Offer Test: 19 Itens ---
  bool isChecklistChecked(int index) => _bool('ot_$index', true);

  int get totalChecklistChecked {
    int count = 0;
    for (int i = 0; i < 19; i++) {
      if (isChecklistChecked(i)) count++;
    }
    return count;
  }

  // --- Branding & Logo do Mecanismo ---
  String get brandLogoUrl => _s('brand_logo_url');
  String get brandName => _s('brand_name');
  bool get hasBrandLogo => brandLogoUrl.trim().isNotEmpty;

  // --- Construtores & Serialização ---

  /// Cria uma instância a partir de um JSON decodificado (do tipo playbook GrowthAI).
  factory PlaybookData.fromJson(Map<String, dynamic> json) {
    final respostas = json['respostas'] is Map
        ? Map<String, dynamic>.from(json['respostas'] as Map)
        : Map<String, dynamic>.from(json);

    return PlaybookData(
      app: (json['app'] ?? 'growthai-playbook').toString(),
      version: (json['version'] as num?)?.toInt() ?? 1,
      salvoEm: (json['salvoEm'] ?? DateTime.now().toIso8601String()).toString(),
      respostas: respostas,
    );
  }

  /// Constrói o Playbook compilando e cruzando as entidades ativas do sistema FlowOS:
  /// [niche] (MarketNiche), [infra] (BizInfra) e [offer] (BizOffer).
  factory PlaybookData.fromSystem({
    required MarketNiche niche,
    BizInfra? infra,
    BizOffer? offer,
    BizBrand? brand,
    List<BizBrand>? allBrands,
    String? marketName,
  }) {
    final m = <String, dynamic>{};

    // Marca & Identidade Visual
    BizBrand? effectiveBrand = brand;
    if (effectiveBrand == null && infra != null && allBrands != null) {
      for (final b in allBrands) {
        if (b.infrastructureId == infra.id) {
          effectiveBrand = b;
          break;
        }
      }
    }
    if (effectiveBrand != null) {
      m['brand_name'] = effectiveBrand.name;
      m['brand_logo_url'] = effectiveBrand.logoUrl;
      m['brand_master_message'] = effectiveBrand.masterMessage;
    }

    // Capa e identificação
    m['m01'] = niche.name;
    m['n_nicho'] = niche.name;
    m['atlas_market'] = marketName ?? 'geral';
    m['atlas_niche'] = niche.id;

    // Market Data
    final md = niche.marketData;
    m['md_cidade'] = md.cidadeFoco;
    m['md_0_1'] = md.numEmpresas;
    m['md_1_1'] = md.crescimentoMercado;
    m['md_2_1'] = md.receitaMediaAnual;
    m['md_3_1'] = md.ticketMedioAov;
    m['md_4_1'] = md.ltvEstimado;
    m['md_5_1'] = md.facilidadeEncontrar;
    m['md_6_1'] = md.facilidadeReunioes;
    m['md_7_1'] = md.potencialEconomico;

    // Money Gap
    final mg = niche.moneyGap;
    m['mg1'] = mg.ondeDinheiroPerdido;
    m['mg2'] = mg.comoGeramClientesHoje;
    m['mg3'] = mg.ondePerdaOportunidade;
    m['mg4'] = mg.oQueDependeManual;
    m['mg5'] = mg.ondeLeadsReceitaEscapam;
    m['mg6'] = mg.problemaApareceRepetidamente;
    m['mg7'] = mg.problemaMaisCaro;

    // Niche Score
    final sc = niche.score;
    m['sc_0'] = sc.mercadoGrande.toString();
    m['sc_1'] = sc.mercadoCrescendo.toString();
    m['sc_2'] = sc.capacidadeFinanceira.toString();
    m['sc_3'] = sc.dorFrequente.toString();
    m['sc_4'] = sc.dorRelevante.toString();
    m['sc_5'] = sc.facilEncontrar.toString();
    m['sc_6'] = sc.facilReunioes.toString();
    m['sc_7'] = sc.valorMensuravel.toString();
    m['sc_8'] = sc.iaFechaGap.toString();
    m['sc_9'] = sc.potencialRecorrencia.toString();

    // Decisão & ICP
    m['n_icp'] = niche.description.isNotEmpty ? niche.description : niche.opportunity.thesis;
    m['n_pq1'] = niche.whyMarket;
    m['n_pq2'] = niche.whyNow;

    // Gap Analysis
    final ga = niche.gapAnalysis;
    m['g_p1'] = ga['prob_what'];
    m['g_p2'] = ga['prob_moment'];
    m['g_p3'] = ga['prob_loss'];
    m['g_p4'] = ga['prob_attempt'];
    m['g_p5'] = ga['prob_why_fails'];
    m['g_ow1'] = ga['old_method'];
    m['g_ow2'] = ga['old_inefficiency'];
    m['g_ow3'] = ga['old_impact'];
    m['g_c1'] = ga['chain_first'];
    m['g_c2'] = ga['chain_second'];
    m['g_c3'] = ga['chain_third'];
    m['g_pv1'] = ga['proof_data'];
    m['g_pv2'] = ga['proof_case'];
    m['g_pv3'] = ga['proof_evidence'];

    // Infraestrutura de IA (se houver infra)
    if (infra != null) {
      final tf = infra.transformationFlowData;
      m['tf1'] = tf['input'] ?? '';
      m['tf2'] = tf['intelligence'] ?? '';
      m['tf3'] = tf['automation'] ?? '';
      m['tf4'] = tf['action'] ?? '';
      m['tf5'] = tf['output'] ?? '';

      final ai = infra.aiUseCaseData;
      m['ai1'] = ai['role'] ?? '';
      m['ai2'] = ai['automated_action'] ?? '';
      m['ai3'] = ai['superiority'] ?? '';
      m['ai_val'] = ai['validated'] ?? 'Não';
      m['ai_case'] = ai['case_evidence'] ?? 'Não';

      final ts = infra.techStackData;
      m['ts1'] = ts['has_crm'] ?? (ts['crm'] != null && ts['crm'] is! List || (ts['crm'] as List?)?.isNotEmpty == true);
      m['ts2'] = ts['has_ai_agent'] ?? (ts['ai_agent'] != null && ts['ai_agent'] is! List || (ts['ai_agent'] as List?)?.isNotEmpty == true);
      m['ts3'] = ts['has_automation'] ?? (ts['automation'] != null && ts['automation'] is! List || (ts['automation'] as List?)?.isNotEmpty == true);
      m['ts4'] = ts['has_data_knowledge'] ?? (ts['data_knowledge'] != null && ts['data_knowledge'] is! List || (ts['data_knowledge'] as List?)?.isNotEmpty == true);
      m['ts5'] = ts['has_integrations'] ?? (ts['integrations'] != null && ts['integrations'] is! List || (ts['integrations'] as List?)?.isNotEmpty == true);
      m['ts6'] = ts['has_reporting'] ?? (ts['reporting'] != null && ts['reporting'] is! List || (ts['reporting'] as List?)?.isNotEmpty == true);

      String resolveTs(dynamic val, String fallback) {
        if (val is List && val.isNotEmpty) {
          final cleaned = val.map((e) => e.toString().trim()).where((s) => s.isNotEmpty && s != 'CRM / System of Record' && s != 'AI / Agent' && s != 'Automation' && s != 'Data / Knowledge' && s != 'Integrations' && s != 'Reporting').toList();
          if (cleaned.isNotEmpty) return cleaned.join(', ');
        }
        if (val is String && val.trim().isNotEmpty && val != 'CRM / System of Record' && val != 'AI / Agent' && val != 'Automation' && val != 'Data / Knowledge' && val != 'Integrations' && val != 'Reporting') {
          return val.trim();
        }
        return fallback;
      }

      m['ts1_desc'] = resolveTs(ts['crm'] ?? ts['crm_desc'], 'Supabase / CRM Próprio + Google Calendar / Clinicorp');
      m['ts2_desc'] = resolveTs(ts['ai_agent'] ?? ts['ai_agent_desc'], 'OpenAI GPT-4o-mini + Whisper (Áudio)');
      m['ts3_desc'] = resolveTs(ts['automation'] ?? ts['automation_desc'], 'n8n (Self-hosted em VPS)');
      m['ts4_desc'] = resolveTs(ts['data_knowledge'] ?? ts['data_knowledge_desc'], 'PostgreSQL + pgvector (RAG Odontológico)');
      m['ts5_desc'] = resolveTs(ts['integrations'] ?? ts['integrations_desc'], 'Evolution API / Z-API (WhatsApp) + Webhooks');
      m['ts6_desc'] = resolveTs(ts['reporting'] ?? ts['reporting_desc'], 'Relatório Executivo Automatizado via WhatsApp');

      final ca = infra.coreAssetsData;
      m['ca1'] = ca['crm_structure'] ?? true;
      m['ca2'] = ca['workflows'] ?? true;
      m['ca3'] = ca['automations'] ?? true;
      m['ca4'] = ca['prompt_master'] ?? true;
      m['ca5'] = ca['ai_agent'] ?? true;
      m['ca6'] = ca['knowledge_base'] ?? true;
      m['ca7'] = ca['templates'] ?? true;
      m['ca8'] = ca['base_integrations'] ?? true;
      m['ca9'] = ca['dashboard_reporting'] ?? true;
      m['ca10'] = ca['sops_checklists'] ?? true;
      m['ca_o'] = ca['other_text'] ?? '';

      final cv = infra.clientVariablesData;
      for (int i = 0; i < cv.length; i++) {
        m['cv${i + 1}'] = cv[i].toString();
      }

      final pt = infra.productizationTestData;
      m['pt'] = pt['percentage'] ?? '80%';
      m['pt_q'] = pt['impediments'] ?? '';

      final mec = infra.uniqueMechanismData;
      m['nm_final'] = mec['chosen_name'] ?? infra.name;
      final names = mec['names'] as List? ?? [];
      for (int i = 0; i < names.length && i < 5; i++) {
        m['nm${i + 1}'] = names[i].toString();
      }
      final diff = mec['differentials'] as Map? ?? {};
      m['wd1'] = diff['novelty'] ?? '';
      m['wd2'] = diff['incomparability'] ?? '';
      m['wd3'] = diff['why_buy'] ?? '';

      final ol = mec['one_liner'] as Map? ?? {};
      m['ol1'] = ol['mechanism'] ?? m['nm_final'];
      m['ol2'] = ol['technology'] ?? '';
      m['ol3'] = ol['input'] ?? '';
      m['ol4'] = ol['result'] ?? '';
      m['ol5'] = ol['old_method'] ?? '';
    }

    // Oferta (se houver oferta)
    if (offer != null) {
      if (offer.plans.isNotEmpty) {
        m['plans_json'] = jsonEncode(offer.plans);
      }
      m['pr1'] = offer.offerTarget.isNotEmpty ? offer.offerTarget : niche.name;
      m['pr2'] = offer.offerResult;
      m['pr3'] = offer.offerMechanism;
      m['pr4'] = offer.offerOldMethod;

      final ve = offer.valueEquation;
      m['ve1'] = ve['problem_eliminated'] ?? offer.problemEliminated;
      m['ve2'] = ve['result_created'] ?? offer.resultCreated;
      m['ve3'] = ve['financial_impact'] ?? offer.financialImpact;
      m['ve4'] = ve['why_now'] ?? offer.whyNow;

      final wg = offer.deliverables;
      for (int i = 0; i < wg.length && i < 5; i++) {
        m['wg${i + 1}'] = wg[i];
      }

      final mon = offer.monetization;
      m['mo_setup'] = mon['setup_fee'] ?? offer.setupFee;
      m['mo_ful'] = mon['fulfillment_cost'] ?? offer.fulfillmentCost;
      m['mo_ret'] = mon['management_retainer'] ?? offer.managementRetainer;
      m['mo_mrg'] = mon['gross_margin'] ?? offer.grossMargin;
      m['mo_cac'] = mon['target_cac'] ?? offer.targetCac;

      final roi = offer.roiLogic;
      m['roi1'] = roi['results_to_breakeven'] ?? offer.resultsToBreakeven;
      m['roi2'] = roi['new_client_value'] ?? offer.newClientValue;
      m['roi3'] = roi['problem_value'] ?? offer.problemValue;
      m['roi4'] = roi['why_obvious'] ?? offer.whyObvious;

      final mm = offer.metaMath;
      m['k_setup'] = mm['setup_medio'] ?? offer.metaSetupMedio;
      m['k_mrr'] = mm['mrr_medio'] ?? offer.metaMrrMedio;
      m['k_novos'] = mm['novos_clientes'] ?? offer.metaNovosClientes;
      m['k_rec'] = mm['clientes_recorrentes'] ?? offer.metaClientesRecorrentes;

      final af = offer.aiFirstData;
      m['f_nicho'] = af['meu_nicho'] ?? offer.aiFirstNicho;
      final icpVal = (af['meu_icp'] ?? offer.aiFirstIcp).toString().trim();
      m['f_icp'] = icpVal;
      if (icpVal.isNotEmpty) {
        m['n_icp'] = icpVal;
      }
      m['f_prob'] = af['meu_problema_1'] ?? offer.aiFirstProblema1;
      m['f_infra'] = af['minha_infraestrutura'] ?? offer.aiFirstInfra;
      m['f_mec'] = af['meu_mecanismo'] ?? offer.aiFirstMecanismo;
      m['f_prom'] = af['minha_promessa'] ?? offer.aiFirstPromessa;
      m['f_setup'] = af['meu_setup'] ?? offer.aiFirstSetup;
      m['f_mrr'] = af['meu_mrr'] ?? offer.aiFirstMrr;
      m['f_meta'] = af['meta_clientes'] ?? offer.aiFirstMetaClientes;

      final ck = offer.aiFirstChecklist;
      for (int i = 0; i < 19; i++) {
        m['ot_$i'] = ck['ot_$i'] ?? true;
      }
    }

    // Fallback inteligente para logo se ainda não definida
    if ((m['brand_logo_url'] == null || m['brand_logo_url'].toString().trim().isEmpty)) {
      final mecLower = (m['nm_final'] ?? infra?.name ?? niche.name).toString().toLowerCase();
      if (mecLower.contains('odonto')) {
        m['brand_logo_url'] = 'assets/branding/odontoflow_engine_logo.png';
      } else if (mecLower.contains('nexaryn')) {
        m['brand_logo_url'] = 'assets/branding/nexaryn_os_logo.png';
      }
    }

    return PlaybookData(respostas: m);
  }

  /// Gera um Playbook AI-First completo (19 seções) para um nicho específico,
  /// aproveitando dados do sistema se disponíveis ou preenchendo automaticamente
  /// com inteligência de negócio adaptada ao nicho.
  factory PlaybookData.gerarParaNicho({
    required String nomeNicho,
    MarketNiche? niche,
    BizInfra? infra,
    BizOffer? offer,
    BizBrand? brand,
    List<BizBrand>? allBrands,
    String? marketName,
  }) {
    final cleanNicho = nomeNicho.trim().isNotEmpty ? nomeNicho.trim() : 'Nicho de Mercado';
    final slug = cleanNicho.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');
    final osName = '${cleanNicho.replaceAll(RegExp(r'\s+'), '')}Flow OS™';

    // Se já tiver nicho do sistema, começamos com os dados dele
    Map<String, dynamic> m = {};
    if (niche != null) {
      m = Map<String, dynamic>.from(PlaybookData.fromSystem(
        niche: niche,
        infra: infra,
        offer: offer,
        brand: brand,
        allBrands: allBrands,
        marketName: marketName,
      ).rawRespostas);
    } else if (offer != null && offer.plans.isNotEmpty) {
      m['plans_json'] = jsonEncode(offer.plans);
    }

    void setIfEmpty(String key, dynamic value) {
      final current = m[key];
      if (current == null || (current is String && current.trim().isEmpty)) {
        m[key] = value;
      }
    }

    // 01 Capa & Identificação
    setIfEmpty('m01', cleanNicho);
    setIfEmpty('n_nicho', cleanNicho);
    setIfEmpty('atlas_market', marketName ?? 'geral');
    setIfEmpty('atlas_niche', slug.isNotEmpty ? slug : 'nicho-alvo');

    // 01 Market Data
    setIfEmpty('md_0_1', '35 a 90 empresas/estabelecimentos na região');
    setIfEmpty('md_1_1', '+7% a +11% a.a.');
    setIfEmpty('md_2_1', r'R$ 480 mil a R$ 1,8 mi');
    setIfEmpty('md_3_1', r'R$ 350 (entrada) · R$ 2.500 (ticket alto)');
    setIfEmpty('md_4_1', r'R$ 3.500 a R$ 10.000');
    setIfEmpty('md_5_1', '5');
    setIfEmpty('md_6_1', '4');
    setIfEmpty('md_7_1', '5');

    // 01 Money Gap
    setIfEmpty('mg1', '  • Leads sem resposta no WhatsApp fora do expediente.\n  • Orçamentos de alto valor esquecidos sem retorno após o primeiro contato.\n  • No-show e faltas em agendamentos/reuniões sem aviso prévio.\n  • Base antiga de clientes parada há mais de 6 meses sem campanhas de reativação.\n  • Horários ociosos na equipe por cancelamentos de última hora.');
    setIfEmpty('mg2', '  • Indicação boca a boca e reputação local.\n  • Instagram: posts orgânicos e anúncios locais patrocinados.\n  • WhatsApp: canal direto de encerramento e agendamento.\n  • Google Meu Negócio / Maps ("perto de mim").');
    setIfEmpty('mg3', '  • Mensagens recebidas à noite ou fins de semana que demoram para ter retorno.\n  • Atendentes que passam preço seco e a conversa morre sem agendamento.\n  • Clientes que compram produto/serviço de entrada e nunca recebem oferta do pacote principal.\n  • Contatos arquivados no WhatsApp que nunca recebem retorno estruturado.');
    setIfEmpty('mg4', '  • Responder mensagens repetitivas no WhatsApp.\n  • Confirmar horários e agendamentos um a um manualmente.\n  • Lembrar e cobrar retornos de orçamentos pendentes.\n  • Organizar lista de espera e remarcações em planilhas ou cadernos.');
    setIfEmpty('mg5', 'A perda de receita em $cleanNicho acontece ao longo de toda a esteira: começa na demora de resposta a novos contatos, intensifica-se quando o preço é informado sem ancoragem de valor, gera no-show entre 20% e 35% e perde de 40% a 70% dos orçamentos abertos por falta de acompanhamento ativo.');

    // 02 Score
    for (int i = 0; i < 10; i++) {
      setIfEmpty('sc_$i', (i == 1 || i == 6) ? '4' : '5');
    }

    // 02 Decisão & ICP
    setIfEmpty('n_icp', 'Proprietários e gestores de $cleanNicho com operação estabelecida, alto volume de atendimentos e orçamentos parados no WhatsApp.');
    setIfEmpty('n_pq1', 'Mercado consolidado, margens saudáveis e alta dependência de atendentes manuais que perdem oportunidades diárias.');
    setIfEmpty('n_pq2', 'Custo de tráfego pago subindo e concorrência aumentando. Não recuperar leads já pagos destrói a margem do negócio.');

    // 03 Gap Analysis
    setIfEmpty('g_p1', 'Orçamentos de alto valor e agendamentos que esfriam no WhatsApp sem retorno estruturado.');
    setIfEmpty('g_p2', 'Logo após o primeiro envio de proposta ou orçamento quando o cliente diz "vou pensar".');
    setIfEmpty('g_p3', r'Perda direta estimada entre R$ 12.000 e R$ 40.000/mês em vendas que já estavam quase fechadas.');
    setIfEmpty('g_p4', 'Cobranças manuais esporádicas da secretária ou envio de mensagens genéricas.');
    setIfEmpty('g_p5', 'Falta de tempo da equipe, receio de parecer insistente e ausência de CRM com cadência programada.');
    setIfEmpty('g_ow1', 'Atendimento reativo: a clínica só responde quando o cliente procura novamente.');
    setIfEmpty('g_ow2', 'Mais de 60% dos orçamentos nunca recebem mais de um contato de acompanhamento.');
    setIfEmpty('g_ow3', 'Clientes fecham com concorrentes que responderam mais rápido ou ofereceram condições mais claras.');
    setIfEmpty('g_c1', 'Primeiro contato: qualificação rápida e condução para o agendamento.');
    setIfEmpty('g_c2', 'Pós-avaliação: acompanhamento sistemático de objeções em D+1, D+3 e D+7.');
    setIfEmpty('g_c3', 'Pós-serviço: reativação contínua e recall programado para novos ciclos.');
    setIfEmpty('g_pv1', 'Mais de 50% dos fechamentos ocorrem após o 3º acompanhamento (que os concorrentes não fazem).');
    setIfEmpty('g_pv2', 'Pilotos anteriores demonstraram aumento de 22% a 38% na taxa de conversão final.');
    setIfEmpty('g_pv3', 'Redução do tempo médio de fechamento de 14 dias para menos de 4 dias.');

    // 04 Infraestrutura de IA
    setIfEmpty('tf1', 'Captação do lead via WhatsApp e registro automático dos dados e do procedimento de interesse.');
    setIfEmpty('tf2', 'Classificação de perfil, objeções identificadas por linguagem natural e priorização comercial.');
    setIfEmpty('tf3', 'Cadência de follow-up automatizada no WhatsApp com quebra de objeções pré-configuradas.');
    setIfEmpty('tf4', 'Agendamento direto na agenda da equipe e notificação com resumo detalhado.');
    setIfEmpty('tf5', r'Receita recuperada em R$/mês, zero leads esquecidos e agenda com presença confirmada.');

    setIfEmpty('ai1', 'Operador de conversão e acompanhamento 24/7 responsável por não deixar nenhum orçamento esfriar.');
    setIfEmpty('ai2', 'Monitorar propostas pendentes, dialogar de forma humanizada e conduzir ao fechamento.');
    setIfEmpty('ai3', 'Velocidade instantânea de resposta, consistência inabalável e escalabilidade sem contratações.');
    setIfEmpty('ai_val', 'Sim');
    setIfEmpty('ai_case', 'Sim');

    for (int i = 1; i <= 6; i++) {
      setIfEmpty('ts$i', true);
    }
    setIfEmpty('ts1_desc', 'Supabase / CRM Próprio + Google Calendar / Clinicorp');
    setIfEmpty('ts2_desc', 'OpenAI GPT-4o-mini + Whisper (Áudio)');
    setIfEmpty('ts3_desc', 'n8n (Self-hosted em VPS)');
    setIfEmpty('ts4_desc', 'PostgreSQL + pgvector (RAG Odontológico)');
    setIfEmpty('ts5_desc', 'Evolution API / Z-API (WhatsApp) + Webhooks');
    setIfEmpty('ts6_desc', 'Relatório Executivo Automatizado via WhatsApp');
    for (int i = 1; i <= 10; i++) {
      setIfEmpty('ca$i', true);
    }
    setIfEmpty('ca_o', 'Calculadora de ROI comercial para o cliente e scripts de quebra de objeção.');
    setIfEmpty('cv1', 'Tom de voz e identidade da empresa');
    setIfEmpty('cv2', 'Catálogo de serviços e tabelas de preço');
    setIfEmpty('cv3', 'Canais de entrada e agenda');
    setIfEmpty('cv4', 'Regras de transbordo para atendente humano');
    setIfEmpty('pt', '85%');
    setIfEmpty('pt_q', '1. Sistemas legados com dados descentralizados.\n2. Adaptação dos atendentes ao transbordo inteligente.\n3. Definição clara das políticas de desconto e parcelamento.');

    // 06 Mecanismo Único
    setIfEmpty('nm_final', osName);
    setIfEmpty('nm1', osName);
    setIfEmpty('nm2', 'Motor de Conversão Ativa™');
    setIfEmpty('nm3', 'Protocolo Recall 360™');
    setIfEmpty('nm4', 'Growth Engine AI™');
    setIfEmpty('nm5', 'Sistema Agenda Cheia™');

    setIfEmpty('wd1', 'Compreende o contexto e a hesitação específica do cliente, respondendo com argumentos personalizados.');
    setIfEmpty('wd2', 'CRMs tradicionais são bancos de dados passivos; nosso sistema é um motor ativo de reconversão.');
    setIfEmpty('wd3', 'O cliente não compra inteligência artificial; compra faturamento extra e tranquilidade operacional.');

    setIfEmpty('ol1', osName);
    setIfEmpty('ol2', 'agentes conversacionais com inteligência de fechamento no WhatsApp');
    setIfEmpty('ol3', 'orçamentos parados e clientes hesitantes');
    setIfEmpty('ol4', 'contratos fechados e agenda consistentemente ocupada');
    setIfEmpty('ol5', 'atendentes sobrecarregadas lembrarem de cobrar retorno.');

    // 07 Oferta
    setIfEmpty('pr1', cleanNicho);
    setIfEmpty('pr2', r'recuperarem de R$ 10.000 a R$ 30.000/mês em orçamentos perdidos e reduzirem o no-show para menos de 10%');
    setIfEmpty('pr3', osName);
    setIfEmpty('pr4', 'contratar mais recepcionistas CLT ou aumentar um único centavo em tráfego pago');

    setIfEmpty('ve1', 'Orçamentos de alto valor esquecidos após o envio da proposta e faltas em atendimentos agendados.');
    setIfEmpty('ve2', 'Acompanhamento inteligente de 100% dos contatos, quebra imediata de dúvidas e reativação contínua.');
    setIfEmpty('ve3', r'Adição direta de R$ 15.000 a R$ 35.000/mês em faturamento bruto reaproveitando oportunidades existentes.');
    setIfEmpty('ve4', 'O custo por lead aumentou e cada orçamento perdido custa cada vez mais caro para o caixa.');

    setIfEmpty('wg1', 'Motor de Recuperação de Orçamentos e Agendamentos no WhatsApp');
    setIfEmpty('wg2', 'Agente de IA Treinado para Qualificação e Quebra de Objeções');
    setIfEmpty('wg3', 'Pipeline de Conversão com Cadência Automática (D+1, D+3, D+7, D+15)');
    setIfEmpty('wg4', 'Dashboard Executivo de ROI e Métricas de Conversão em Tempo Real');
    setIfEmpty('wg5', 'Treinamento Prático da Equipe e Alinhamento de Transbordo Humano');

    setIfEmpty('guarantee', r'30 dias de acompanhamento garantido ou suporte integral até o primeiro retorno comprovado.');
    setIfEmpty('bonuses', 'Treinamento da recepção, Script de fechamento para orçamentos de alto valor, Calculadora de ROI.');

    // 08 Monetização & R$100K Model
    setIfEmpty('mo_setup', r'R$ 3.500 a R$ 6.000');
    setIfEmpty('mo_ret', r'R$ 1.800 a R$ 2.800/mês');
    setIfEmpty('mo_ful', r'R$ 380/mês');
    setIfEmpty('mo_mrg', '78% a 85%');
    setIfEmpty('mo_cac', r'R$ 900 a R$ 1.400');

    setIfEmpty('roi1', 'Apenas 1 a 2 novos fechamentos recuperados por mês já pagam todo o investimento.');
    setIfEmpty('roi2', r'Cada cliente adicional gera entre R$ 2.000 e R$ 6.000 de margem limpa.');
    setIfEmpty('roi3', r'O custo de não ter o sistema é superior a R$ 15.000/mês em orçamentos perdidos.');
    setIfEmpty('roi4', r'Investir R$ 2.000 para recuperar R$ 15.000 é uma decisão puramente matemática.');

    setIfEmpty('k_setup', r'R$ 4.500');
    setIfEmpty('k_mrr', r'R$ 2.200');
    setIfEmpty('k_novos', '4 a 6');
    setIfEmpty('k_rec', '35 a 45');

    // 09 Blueprint
    setIfEmpty('f_nicho', cleanNicho);
    setIfEmpty('f_icp', 'Proprietários de $cleanNicho');
    setIfEmpty('f_prob', 'Orçamentos que não fecham e faltas em agendamentos');
    setIfEmpty('f_infra', osName);
    setIfEmpty('f_mec', 'Motor de Conversão Ativa no WhatsApp');
    setIfEmpty('f_prom', r'Recuperar R$ 10k a R$ 30k/mês em vendas perdidas');
    setIfEmpty('f_setup', r'R$ 4.500');
    setIfEmpty('f_mrr', r'R$ 2.200/mês');
    setIfEmpty('f_meta', '40 clientes ativos');

    for (int i = 0; i < 19; i++) {
      setIfEmpty('ot_$i', true);
    }

    return PlaybookData(respostas: m);
  }

  /// Retorna o mapa pronto para exportar como JSON no mesmo formato do GrowthAI Playbook.
  Map<String, dynamic> toJson() => {
        'app': app,
        'version': version,
        'salvoEm': salvoEm,
        'respostas': rawRespostas,
      };

  String toPrettyJson() => const JsonEncoder.withIndent('  ').convert(toJson());
}
