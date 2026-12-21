import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/business.dart';
import '../data/business_market.dart';
import 'alinhamento_theme.dart';

/// Página dedicada para criação e edição de uma Oferta Comercial.
class OfferEditorScreen extends ConsumerStatefulWidget {
  final BizOffer offer;

  const OfferEditorScreen({
    super.key,
    required this.offer,
  });

  @override
  ConsumerState<OfferEditorScreen> createState() => _OfferEditorScreenState();
}

class _OfferEditorScreenState extends ConsumerState<OfferEditorScreen> {
  int _tab = 0;
  late final Map<String, TextEditingController> _fields = {
    for (final key in [
      'name', 'category', 'description', 'positioning', 'personality',
      'headline', 'expanded_promise', 'deliverables', 'guarantee', 'bonuses',
      'target', 'problem', 'mechanism', 'result', 'old_method',
      // B · Value Equation
      'problem_eliminated', 'result_created', 'financial_impact', 'why_now',
      // D · Monetization
      'setup_fee', 'fulfillment_cost', 'target_cac', 'management_retainer', 'gross_margin',
      // E · ROI Logic
      'results_to_breakeven', 'new_client_value', 'problem_value', 'why_obvious',
      // F · Metas
      'setup_medio', 'mrr_medio', 'novos_clientes', 'clientes_recorrentes',
      // G · AI-First
      'meu_nicho', 'meu_icp', 'meu_problema_1', 'minha_infraestrutura', 'meu_mecanismo',
      'minha_promessa', 'meu_setup', 'meu_mrr', 'meta_clientes',
    ])
      key: TextEditingController(),
  };

  final List<TextEditingController> _deliverableControllers = [];
  final List<_OfferPlanDraft> _planDrafts = [];
  final Map<String, bool> _aiFirstChecklist = {};
  late String _pricingModel = widget.offer.pricingModel;
  late String _status = widget.offer.status;
  late String? _marketId = widget.offer.marketId;
  late String? _infrastructureId = widget.offer.infrastructureId;
  bool _saving = false;
  Timer? _autoSaveTimer;
  String? _currentOfferId;
  DateTime? _lastSaved;

  @override
  void initState() {
    super.initState();
    _currentOfferId = widget.offer.id.isNotEmpty ? widget.offer.id : null;
    _populateFromOffer(widget.offer);
    _attachAutoSaveListeners();
  }

  void _populateFromOffer(BizOffer o) {
    if (o.name.isNotEmpty) _fields['name']!.text = o.name;
    if (o.category.isNotEmpty) _fields['category']!.text = o.category;
    if (o.description.isNotEmpty) _fields['description']!.text = o.description;
    if (o.positioning.isNotEmpty) _fields['positioning']!.text = o.positioning;
    if (o.personality.isNotEmpty) _fields['personality']!.text = o.personality;
    if (o.headline.isNotEmpty) _fields['headline']!.text = o.headline;
    if (o.expandedPromise.isNotEmpty) _fields['expanded_promise']!.text = o.expandedPromise;
    if (o.plans.isNotEmpty && _planDrafts.isEmpty) {
      _planDrafts.clear();
      _planDrafts.addAll(o.plans.map(_OfferPlanDraft.fromMap));
    }
    if (o.deliverables.isNotEmpty) {
      _fields['deliverables']!.text = o.deliverables.join(', ');
      _deliverableControllers.clear();
      for (final d in o.deliverables) {
        final c = TextEditingController(text: d);
        c.addListener(_scheduleAutoSave);
        _deliverableControllers.add(c);
      }
    } else if (_deliverableControllers.isEmpty) {
      final c = TextEditingController(text: '');
      c.addListener(_scheduleAutoSave);
      _deliverableControllers.add(c);
    }
    if (o.guarantee.isNotEmpty) _fields['guarantee']!.text = o.guarantee;
    if (o.bonuses.isNotEmpty) _fields['bonuses']!.text = o.bonuses.join(', ');

    // The Promise (A promessa)
    if (o.offerTarget.isNotEmpty) {
      _fields['target']!.text = o.offerTarget;
    } else if (o.id.isEmpty && _fields['target']!.text.isEmpty) {
      _fields['target']!.text = 'clínicas odontológicas particulares';
    }
    if (o.offerResult.isNotEmpty) {
      _fields['result']!.text = o.offerResult;
    } else if (o.id.isEmpty && _fields['result']!.text.isEmpty) {
      _fields['result']!.text = r'recuperarem de R$ 10.000 a R$ 30.000/mês em orçamentos de alto valor e reduzirem o no-show para menos de 10%';
    }
    if (o.offerMechanism.isNotEmpty) {
      _fields['mechanism']!.text = o.offerMechanism;
    } else if (o.id.isEmpty && _fields['mechanism']!.text.isEmpty) {
      _fields['mechanism']!.text = 'OdontoFlow OS™';
    }
    if (o.offerOldMethod.isNotEmpty) {
      _fields['old_method']!.text = o.offerOldMethod;
    } else if (o.id.isEmpty && _fields['old_method']!.text.isEmpty) {
      _fields['old_method']!.text = 'secretárias sobrecarregadas lembrarem de cobrar retorno no WhatsApp.';
    }

    // B · Value Equation
    if (o.problemEliminated.isNotEmpty) _fields['problem_eliminated']!.text = o.problemEliminated;
    if (o.resultCreated.isNotEmpty) _fields['result_created']!.text = o.resultCreated;
    if (o.financialImpact.isNotEmpty) _fields['financial_impact']!.text = o.financialImpact;
    if (o.whyNow.isNotEmpty) _fields['why_now']!.text = o.whyNow;

    // D · Monetization
    if (o.setupFee.isNotEmpty) _fields['setup_fee']!.text = o.setupFee;
    if (o.fulfillmentCost.isNotEmpty) _fields['fulfillment_cost']!.text = o.fulfillmentCost;
    if (o.targetCac.isNotEmpty) _fields['target_cac']!.text = o.targetCac;
    if (o.managementRetainer.isNotEmpty) _fields['management_retainer']!.text = o.managementRetainer;
    if (o.grossMargin.isNotEmpty) _fields['gross_margin']!.text = o.grossMargin;

    // E · ROI Logic
    if (o.resultsToBreakeven.isNotEmpty) _fields['results_to_breakeven']!.text = o.resultsToBreakeven;
    if (o.newClientValue.isNotEmpty) _fields['new_client_value']!.text = o.newClientValue;
    if (o.problemValue.isNotEmpty) _fields['problem_value']!.text = o.problemValue;
    if (o.whyObvious.isNotEmpty) _fields['why_obvious']!.text = o.whyObvious;

    // F · Metas
    if (o.metaSetupMedio.isNotEmpty) _fields['setup_medio']!.text = o.metaSetupMedio;
    if (o.metaMrrMedio.isNotEmpty) _fields['mrr_medio']!.text = o.metaMrrMedio;
    if (o.metaNovosClientes.isNotEmpty) _fields['novos_clientes']!.text = o.metaNovosClientes;
    if (o.metaClientesRecorrentes.isNotEmpty) _fields['clientes_recorrentes']!.text = o.metaClientesRecorrentes;

    // G · AI-First
    if (o.aiFirstNicho.isNotEmpty) _fields['meu_nicho']!.text = o.aiFirstNicho;
    if (o.aiFirstIcp.isNotEmpty) _fields['meu_icp']!.text = o.aiFirstIcp;
    if (o.aiFirstProblema1.isNotEmpty) _fields['meu_problema_1']!.text = o.aiFirstProblema1;
    if (o.aiFirstInfra.isNotEmpty) _fields['minha_infraestrutura']!.text = o.aiFirstInfra;
    if (o.aiFirstMecanismo.isNotEmpty) _fields['meu_mecanismo']!.text = o.aiFirstMecanismo;
    if (o.aiFirstPromessa.isNotEmpty) _fields['minha_promessa']!.text = o.aiFirstPromessa;
    if (o.aiFirstSetup.isNotEmpty) _fields['meu_setup']!.text = o.aiFirstSetup;
    if (o.aiFirstMrr.isNotEmpty) _fields['meu_mrr']!.text = o.aiFirstMrr;
    if (o.aiFirstMetaClientes.isNotEmpty) _fields['meta_clientes']!.text = o.aiFirstMetaClientes;
    if (o.aiFirstChecklist.isNotEmpty) _aiFirstChecklist.addAll(o.aiFirstChecklist);

    if (o.pricingModel.isNotEmpty) _pricingModel = o.pricingModel;
    if (o.status.isNotEmpty) _status = o.status;
    if (o.marketId != null) _marketId = o.marketId;
    if (o.infrastructureId != null) _infrastructureId = o.infrastructureId;
  }

  void _attachAutoSaveListeners() {
    for (final c in _fields.values) {
      c.addListener(_scheduleAutoSave);
    }
    for (final p in _planDrafts) {
      p.attachListener(_scheduleAutoSave);
    }
  }

  void _scheduleAutoSave() {
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      _autoSalvar(silent: true);
    });
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    for (final c in _fields.values) {
      c.dispose();
    }
    for (final c in _deliverableControllers) {
      c.dispose();
    }
    for (final p in _planDrafts) {
      p.dispose();
    }
    super.dispose();
  }

  void _addEmptyDeliverable() {
    final c = TextEditingController();
    c.addListener(_scheduleAutoSave);
    setState(() => _deliverableControllers.add(c));
    _scheduleAutoSave();
  }

  void _removeDeliverable(int index) {
    setState(() {
      final c = _deliverableControllers.removeAt(index);
      c.dispose();
    });
    _scheduleAutoSave();
  }

  String _computedSentence() {
    final t = _fields['target']!.text.trim();
    final r = _fields['result']!.text.trim();
    final m = _fields['mechanism']!.text.trim();
    final o = _fields['old_method']!.text.trim();
    if (t.isEmpty && r.isEmpty && m.isEmpty && o.isEmpty) return '';
    return 'Nós ajudamos ${t.isEmpty ? '[nicho]' : t} a ${r.isEmpty ? '[resultado]' : r} através do ${m.isEmpty ? '[mecanismo]' : m} sem ${o.isEmpty ? '[método antigo]' : o}';
  }

  List<Map<String, dynamic>> _plans() => _planDrafts.map((plan) => plan.toJson()).toList();

  void _adicionarPlano() {
    final plan = _OfferPlanDraft();
    plan.attachListener(_scheduleAutoSave);
    setState(() => _planDrafts.add(plan));
    _scheduleAutoSave();
  }

  void _removerPlano(int index) {
    final plan = _planDrafts.removeAt(index);
    plan.dispose();
    setState(() {});
    _scheduleAutoSave();
  }

  Map<String, String> _getOfferContext() {
    final companyRow = ref.read(businessMarketsProvider).valueOrNull;
    final biz = ref.read(businessProvider).valueOrNull;

    final offerName = _fields['name']!.text.trim().isNotEmpty
        ? _fields['name']!.text.trim()
        : (widget.offer.name.isNotEmpty ? widget.offer.name : 'Oferta Comercial');

    final currentTarget = _fields['target']!.text.trim();
    final currentMechanism = _fields['mechanism']!.text.trim();

    MarketNiche? nicho;
    if (companyRow != null) {
      final rawMarkets = companyRow['markets'];
      final List<Map<String, dynamic>> marketsList = rawMarkets is List
          ? rawMarkets.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList()
          : const [];
      for (final m in marketsList) {
        if (_marketId != null && m['id']?.toString() == _marketId) {
          final details = Map<String, dynamic>.from(m['details'] as Map? ?? const {});
          final structured = MarketStructuredData.fromDetails(details);
          if (structured.niches.isNotEmpty) {
            nicho = structured.niches.first;
            break;
          }
        }
      }
      if (nicho == null && marketsList.isNotEmpty) {
        for (final m in marketsList) {
          final details = Map<String, dynamic>.from(m['details'] as Map? ?? const {});
          final structured = MarketStructuredData.fromDetails(details);
          if (structured.niches.isNotEmpty) {
            nicho = structured.niches.first;
            break;
          }
        }
      }
    }

    String connectedInfraName = '';
    if (_infrastructureId != null && biz != null) {
      final infra = biz.infrastructures.where((i) => i.id == _infrastructureId).firstOrNull;
      if (infra != null) {
        connectedInfraName = infra.name;
      }
    }

    final nomeNicho = nicho?.name ?? (currentTarget.isNotEmpty ? currentTarget : 'Nicho de Mercado');
    final mecanismoNome = currentMechanism.isNotEmpty
        ? currentMechanism
        : (connectedInfraName.isNotEmpty ? connectedInfraName : 'Mecanismo Único Proprietário');
    final gapProblem = nicho?.gapAnalysis['problem_attack'] ?? _fields['problem_eliminated']!.text.trim();
    final gapLoss = nicho?.gapAnalysis['problem_loss'] ?? '';
    final moneyWhere = nicho?.moneyGap.ondeDinheiroPerdido ?? '';
    final thesis = nicho?.opportunity.thesis ?? '';

    return {
      'offerName': offerName,
      'nomeNicho': nomeNicho,
      'mecanismoNome': mecanismoNome,
      'connectedInfraName': connectedInfraName,
      'gapProblem': gapProblem,
      'gapLoss': gapLoss,
      'moneyWhere': moneyWhere,
      'thesis': thesis,
      'sentence': _computedSentence(),
    };
  }

  void _copyToClipboard(String text, String message, {Color color = const Color(0xFF34D399)}) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _copyPromiseAiPrompt() {
    final ctx = _getOfferContext();
    final prompt = StringBuffer();
    prompt.writeln('# 💎 CRIAÇÃO DA PROMESSA DA OFERTA (THE ONE-SENTENCE OFFER · \$100M OFFERS)');
    prompt.writeln('No mesmo chat e contexto anterior do nicho e do Mecanismo Único, agora vamos construir a **Promessa Central Irresistível (The Promise)** para esta oferta:');
    prompt.writeln();
    prompt.writeln('## 📌 CONTEXTO ATIVO:');
    prompt.writeln('- **Oferta Comercial:** ${ctx['offerName']}');
    prompt.writeln('- **Nicho / Segmento:** ${ctx['nomeNicho']}');
    if (ctx['mecanismoNome']!.isNotEmpty) prompt.writeln('- **Mecanismo Único:** ${ctx['mecanismoNome']}');
    if (ctx['connectedInfraName']!.isNotEmpty) prompt.writeln('- **Infraestrutura Conectada:** ${ctx['connectedInfraName']}');
    if (ctx['gapProblem']!.isNotEmpty) prompt.writeln('- **Problema Nº 1 a eliminar:** ${ctx['gapProblem']}');
    if (ctx['gapLoss']!.isNotEmpty) prompt.writeln('- **O que a empresa perde hoje:** ${ctx['gapLoss']}');
    if (ctx['moneyWhere']!.isNotEmpty) prompt.writeln('- **Vazamento de dinheiro identificado:** ${ctx['moneyWhere']}');
    if (ctx['thesis']!.isNotEmpty) prompt.writeln('- **Tese da oportunidade:** ${ctx['thesis']}');
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln();
    prompt.writeln('## 📋 ESTRUTURAÇÃO DA PROMESSA (MAD-LIBS FRAMEWORK):');
    prompt.writeln('Crie 3 opções poderosas e persuasivas da promessa na fórmula:');
    prompt.writeln('**"Nós ajudamos [1. Nicho/ICP] a [2. Resultado Específico & Mensurável] através de [3. Mecanismo Único] sem [4. Maior Dor / Método Antigo / Sacrifício]."**');
    prompt.writeln();
    prompt.writeln('### 1. PÚBLICO / NICHO (Nós ajudamos):');
    prompt.writeln('- Definição clara e atrativa do cliente ideal (ICP).');
    prompt.writeln();
    prompt.writeln('### 2. RESULTADO DOS SONHOS (A alcançarem / conquistarem):');
    prompt.writeln('- Benefício financeiro, de tempo ou operacional tangível (ex.: recuperar de R\$ 10k a 30k/mês, reduzir no-show para menos de 10%).');
    prompt.writeln();
    prompt.writeln('### 3. MECANISMO ÚNICO (Por meio do):');
    prompt.writeln('- O nome do veículo/stack proprietária que dá autoridade imediata à promessa.');
    prompt.writeln();
    prompt.writeln('### 4. MÉTODO ANTIGO / DOR EVITADA (Sem depender de):');
    prompt.writeln('- O esforço, processo manual frustrante ou custo que o cliente quer evitar.');
    prompt.writeln();
    prompt.writeln('### 💡 FORMATO DE RESPOSTA OBRIGATÓRIO (SEM TEXTÕES):');
    prompt.writeln('- SEM TEXTÕES NEM EXPLICAÇÕES: Apresente a frase completa pronta para o campo Headline, seguida dos 4 campos individuais em 1 única linha cada.');
    prompt.writeln('- Todos os valores monetários em R\$ com ponto separador de milhar (ex.: R\$ 2.000, R\$ 10.000).');

    _copyToClipboard(prompt.toString(), 'Perguntas da Promessa copiadas! Cole no mesmo chat da IA.');
  }

  void _copyValueEquationAiPrompt() {
    final ctx = _getOfferContext();
    final prompt = StringBuffer();
    prompt.writeln('# ⚖️ EQUAÇÃO DE VALOR DA OFERTA (\$100M OFFERS · ALEX HORMOZI)');
    prompt.writeln('No mesmo chat e contexto anterior da oferta e da promessa, vamos agora destrinchar a **Equação de Valor** para maximizar a conversão:');
    prompt.writeln();
    prompt.writeln('## 📌 CONTEXTO ATIVO:');
    prompt.writeln('- **Oferta Comercial:** ${ctx['offerName']}');
    prompt.writeln('- **Nicho / Segmento:** ${ctx['nomeNicho']}');
    if (ctx['mecanismoNome']!.isNotEmpty) prompt.writeln('- **Mecanismo Único:** ${ctx['mecanismoNome']}');
    if (ctx['sentence']!.isNotEmpty) prompt.writeln('- **Promessa Central:** ${ctx['sentence']}');
    if (ctx['gapProblem']!.isNotEmpty) prompt.writeln('- **Problema Nº 1 a eliminar:** ${ctx['gapProblem']}');
    if (ctx['gapLoss']!.isNotEmpty) prompt.writeln('- **O que a empresa perde hoje:** ${ctx['gapLoss']}');
    if (ctx['thesis']!.isNotEmpty) prompt.writeln('- **Tese de Oportunidade:** ${ctx['thesis']}');
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln();
    prompt.writeln('## 📋 PERGUNTAS ESTRATÉGICAS DA EQUAÇÃO DE VALOR:');
    prompt.writeln('Com base na fórmula do Valor = (Dream Outcome × Likelihood) / (Time Delay × Effort & Sacrifice), responda:');
    prompt.writeln();
    prompt.writeln('### 1. PROBLEMA QUE ELIMINAMOS:');
    prompt.writeln('- Qual a dor central, gargalo ou sangramento estancado definitivamente? Como o cliente sofre sem a nossa solução?');
    prompt.writeln();
    prompt.writeln('### 2. RESULTADO QUE CRIAMOS:');
    prompt.writeln('- O que passa a acontecer no dia a dia do cliente quando o sistema está ativo? (Dream outcome claro e tangível)');
    prompt.writeln();
    prompt.writeln('### 3. IMPACTO FINANCEIRO POTENCIAL:');
    prompt.writeln('- Qual o retorno financeiro esperado em R\$ por mês? (Ex.: recuperação de orçamentos perdidos, novas vendas geradas)');
    prompt.writeln();
    prompt.writeln('### 4. POR QUE ISSO IMPORTA AGORA?:');
    prompt.writeln('- Qual o custo de inação? O que o cliente perde a cada semana ou mês adiando a decisão?');
    prompt.writeln();
    prompt.writeln('### 💡 FORMATO DE RESPOSTA OBRIGATÓRIO (SEM TEXTÕES):');
    prompt.writeln('- SEM TEXTÕES NEM SUBTÓPICOS: Responda em parágrafos únicos e ultra-compactos (1 a 2 linhas por campo), direto ao ponto.');
    prompt.writeln('- Todos os valores monetários em R\$ com ponto separador de milhar brasileiro (ex.: R\$ 2.000, R\$ 10.000, R\$ 480.000).');

    _copyToClipboard(prompt.toString(), 'Perguntas da Equação de Valor copiadas! Cole no mesmo chat da IA.', color: const Color(0xFF6366F1));
  }

  void _copyWhatTheyGetAiPrompt() {
    final ctx = _getOfferContext();
    final prompt = StringBuffer();
    prompt.writeln('# 📦 O QUE ELES GANHAM · ENTREGÁVEIS, GARANTIA & BÔNUS (\$100M OFFERS)');
    prompt.writeln('No mesmo chat e contexto anterior, vamos empilhar valor e reverter o risco para a oferta:');
    prompt.writeln();
    prompt.writeln('## 📌 CONTEXTO ATIVO:');
    prompt.writeln('- **Oferta Comercial:** ${ctx['offerName']}');
    prompt.writeln('- **Nicho / Segmento:** ${ctx['nomeNicho']}');
    if (ctx['mecanismoNome']!.isNotEmpty) prompt.writeln('- **Mecanismo Único:** ${ctx['mecanismoNome']}');
    if (ctx['sentence']!.isNotEmpty) prompt.writeln('- **Promessa:** ${ctx['sentence']}');
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln();
    prompt.writeln('## 📋 ESTRUTURAÇÃO DE ENTREGÁVEIS & GARANTIA:');
    prompt.writeln('### 1. ENTREGÁVEIS PRINCIPAIS (What They Get):');
    prompt.writeln('- Liste de 3 a 5 entregáveis centrais de alto valor percebido (soluções, não tarefas operacionais). Foco no resultado e no Mecanismo.');
    prompt.writeln();
    prompt.writeln('### 2. GARANTIA IRRESISTÍVEL (Reversão de Risco):');
    prompt.writeln('- Crie 2 opções de garantia poderosa: uma condicional (baseada em ação/resultado) e uma incondicional (satisfação).');
    prompt.writeln('- Ex.: "30 dias de garantia incondicional ou acompanhamento gratuito até recuperar os primeiros R\$ 10.000".');
    prompt.writeln();
    prompt.writeln('### 3. BÔNUS DE ACELERAÇÃO:');
    prompt.writeln('- Crie de 2 a 3 bônus exclusivos que resolvem o próximo problema do cliente (ex.: treinamentos, scripts prontos, playbooks).');
    prompt.writeln();
    prompt.writeln('### 💡 FORMATO DE RESPOSTA OBRIGATÓRIO (SEM TEXTÕES):');
    prompt.writeln('- Direto ao ponto e sem enrolação: Entregáveis em tópicos de 1 linha cada, Garantia em parágrafo único de 2 linhas e Bônus em 1 linha cada.');
    prompt.writeln('- Todos os valores monetários em R\$ com ponto separador de milhar (ex.: R\$ 2.000, R\$ 10.000).');

    _copyToClipboard(prompt.toString(), 'Perguntas de O Que Eles Ganham copiadas! Cole no mesmo chat da IA.', color: const Color(0xFFF59E0B));
  }

  void _copyMonetizationAiPrompt() {
    final ctx = _getOfferContext();
    final prompt = StringBuffer();
    prompt.writeln('# 💰 MONETIZAÇÃO & PRECIFICAÇÃO PREMIUM (SETUP + RECORRÊNCIA)');
    prompt.writeln('No mesmo chat e contexto anterior, vamos calibrar a precificação e unit economics da oferta:');
    prompt.writeln();
    prompt.writeln('## 📌 CONTEXTO ATIVO:');
    prompt.writeln('- **Oferta Comercial:** ${ctx['offerName']}');
    prompt.writeln('- **Nicho / Segmento:** ${ctx['nomeNicho']}');
    if (ctx['mecanismoNome']!.isNotEmpty) prompt.writeln('- **Mecanismo Único:** ${ctx['mecanismoNome']}');
    if (ctx['sentence']!.isNotEmpty) prompt.writeln('- **Promessa:** ${ctx['sentence']}');
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln();
    prompt.writeln('## 📋 DEFINIÇÃO DE PRECIFICAÇÃO E MARGENS:');
    prompt.writeln('Considerando um modelo híbrido de implementação de alto valor (Setup) + acompanhamento contínuo (Retainer/MRR):');
    prompt.writeln();
    prompt.writeln('### 1. SETUP / RELEASE FEE:');
    prompt.writeln('- Qual o valor justo e defensável de taxa de implementação na entrada? (Ex.: R\$ 3.000 a R\$ 15.000)');
    prompt.writeln();
    prompt.writeln('### 2. CUSTO DE FULFILLMENT:');
    prompt.writeln('- Qual o custo estimado mensal de APIs, servidores e horas operacionais para entregar e manter essa solução?');
    prompt.writeln();
    prompt.writeln('### 3. CAC ALVO (Custo de Aquisição de Cliente):');
    prompt.writeln('- Quanto podemos pagar para adquirir um cliente e manter payback imediato no setup?');
    prompt.writeln();
    prompt.writeln('### 4. MANAGEMENT / RETAINER MENSAL:');
    prompt.writeln('- Qual a mensalidade recorrente (MRR) justa para sustentação, evolução e suporte técnico? (Ex.: R\$ 1.200 a R\$ 3.500/mês)');
    prompt.writeln();
    prompt.writeln('### 5. MARGEM BRUTA ALVO (%):');
    prompt.writeln('- Qual a projeção de margem bruta percentual saudável? (Meta: > 75%)');
    prompt.writeln();
    prompt.writeln('### 💡 FORMATO DE RESPOSTA OBRIGATÓRIO (SEM TEXTÕES):');
    prompt.writeln('- Respostas ultra-sintéticas de 1 linha por item, sem justificativas longas.');
    prompt.writeln('- Valores obrigatórios em R\$ com ponto separador de milhar (ex.: Setup: R\$ 5.000, Retainer: R\$ 2.500/mês).');

    _copyToClipboard(prompt.toString(), 'Perguntas de Monetização copiadas! Cole no mesmo chat da IA.', color: const Color(0xFF10B981));
  }

  void _copyRoiLogicAiPrompt() {
    final ctx = _getOfferContext();
    final prompt = StringBuffer();
    prompt.writeln('# 📈 LÓGICA DE ROI · A CONTA ECONOMICAMENTE ÓBVIA (NO-BRAINER)');
    prompt.writeln('No mesmo chat e contexto anterior, vamos construir a matemática de ROI e o argumento de fechamento:');
    prompt.writeln();
    prompt.writeln('## 📌 CONTEXTO ATIVO:');
    prompt.writeln('- **Oferta Comercial:** ${ctx['offerName']}');
    prompt.writeln('- **Nicho / Segmento:** ${ctx['nomeNicho']}');
    if (ctx['mecanismoNome']!.isNotEmpty) prompt.writeln('- **Mecanismo Único:** ${ctx['mecanismoNome']}');
    if (ctx['sentence']!.isNotEmpty) prompt.writeln('- **Promessa:** ${ctx['sentence']}');
    if (ctx['gapProblem']!.isNotEmpty) prompt.writeln('- **Problema Resolvido:** ${ctx['gapProblem']}');
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln();
    prompt.writeln('## 📋 MATEMÁTICA DE RETORNO DO INVESTIMENTO (ROI):');
    prompt.writeln('Responda às 4 perguntas que tornam o investimento óbvio na mesa de negociação:');
    prompt.writeln();
    prompt.writeln('### 1. QUANTOS CLIENTES/RESULTADOS PARA O BREAKEVEN?');
    prompt.writeln('- Quantas vendas ou clientes fechados o cliente precisa conquistar para pagar 100% da solução? (Ex.: "Apenas 1 a 2 novos clientes já pagam o setup integralmente")');
    prompt.writeln();
    prompt.writeln('### 2. QUANTO VALE UM NOVO CLIENTE PARA ELE?');
    prompt.writeln('- Qual o ticket médio ou LTV que um cliente gera no negócio dele?');
    prompt.writeln();
    prompt.writeln('### 3. QUANTO VALE O PROBLEMA QUE ESTAMOS RESOLVENDO?');
    prompt.writeln('- Quanto dinheiro ele perde hoje todo mês deixando esse problema sem solução?');
    prompt.writeln();
    prompt.writeln('### 4. POR QUE O INVESTIMENTO É ECONOMICAMENTE ÓBVIO?');
    prompt.writeln('- O pitch irrefutável comparando o custo da inação vs o valor da contratação (ex.: "O investimento custa menos de 10% do dinheiro que já fica na mesa todo mês").');
    prompt.writeln();
    prompt.writeln('### 💡 FORMATO DE RESPOSTA OBRIGATÓRIO (SEM TEXTÕES):');
    prompt.writeln('- Responda às 4 perguntas em parágrafos únicos e ultra-compactos (1 a 2 linhas cada), sem textão ou floreios.');
    prompt.writeln('- Todos os valores monetários em R\$ com ponto separador de milhar (ex.: R\$ 2.000, R\$ 10.000).');

    _copyToClipboard(prompt.toString(), 'Perguntas de Lógica de ROI copiadas! Cole no mesmo chat da IA.', color: const Color(0xFF8B5CF6));
  }

  void _copyMetasAiPrompt() {
    final ctx = _getOfferContext();
    final prompt = StringBuffer();
    prompt.writeln('# 🎯 METAS & MATEMÁTICA DO NEGÓCIO AI-FIRST (THE \$100K MATH)');
    prompt.writeln('No mesmo chat e contexto anterior da oferta, do nicho e da precificação, vamos agora desenhar a **Matemática do Negócio**:');
    prompt.writeln();
    prompt.writeln('## 📌 CONTEXTO ATIVO:');
    prompt.writeln('- **Oferta Comercial:** ${ctx['offerName']}');
    prompt.writeln('- **Nicho / Segmento:** ${ctx['nomeNicho']}');
    if (ctx['mecanismoNome']!.isNotEmpty) prompt.writeln('- **Mecanismo Único:** ${ctx['mecanismoNome']}');
    if (ctx['sentence']!.isNotEmpty) prompt.writeln('- **Promessa:** ${ctx['sentence']}');
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln();
    prompt.writeln('## 📋 PARÂMETROS DA CONTA (CENÁRIO DE CRESCIMENTO):');
    prompt.writeln('Com o objetivo de construir uma receita previsível de R\$ 30K a R\$ 100K/mês combinando setup + mensalidade recorrente (MRR):');
    prompt.writeln();
    prompt.writeln('### 1. SETUP MÉDIO POR CLIENTE:');
    prompt.writeln('- Qual o valor sugerido de setup por novo cliente? (Ex.: R\$ 3.000 a R\$ 5.000)');
    prompt.writeln();
    prompt.writeln('### 2. MRR MÉDIO POR CLIENTE:');
    prompt.writeln('- Qual a mensalidade recorrente média por cliente retido? (Ex.: R\$ 1.200 a R\$ 2.000/mês)');
    prompt.writeln();
    prompt.writeln('### 3. NOVOS CLIENTES / MÊS:');
    prompt.writeln('- Quantos novos clientes por mês é uma meta realista para o ritmo de aquisição? (Ex.: 2 a 4 novos clientes/mês)');
    prompt.writeln();
    prompt.writeln('### 4. CLIENTES RECORRENTES ATIVOS:');
    prompt.writeln('- Quantos clientes ativos na base para atingir estabilidade de caixa? (Ex.: 10 a 20 clientes recorrentes)');
    prompt.writeln();
    prompt.writeln('### 💡 FORMATO DE RESPOSTA OBRIGATÓRIO (SEM TEXTÕES):');
    prompt.writeln('- Indique apenas os números exatos recomendados para os 4 parâmetros e o cálculo final em formato conciso de 1 linha por item.');
    prompt.writeln('- Utilize sempre o ponto como separador de milhar (ex.: R\$ 3.000, R\$ 10.000, R\$ 50.000/mês).');

    _copyToClipboard(prompt.toString(), 'Perguntas de Metas copiadas! Cole no mesmo chat da IA.', color: const Color(0xFFA78BFA));
  }

  void _copyAiFirstAiPrompt() {
    final ctx = _getOfferContext();
    final prompt = StringBuffer();
    prompt.writeln('# 🤖 CONSOLIDAÇÃO DO NEGÓCIO AI-FIRST & VALIDAÇÃO (OFFER TEST)');
    prompt.writeln('No mesmo chat e contexto anterior, vamos consolidar o **One-Pager AI-First** e responder aos critérios do AI-First Offer Test:');
    prompt.writeln();
    prompt.writeln('## 📌 CONTEXTO ATIVO:');
    prompt.writeln('- **Oferta Comercial:** ${ctx['offerName']}');
    prompt.writeln('- **Nicho / Segmento:** ${ctx['nomeNicho']}');
    if (ctx['mecanismoNome']!.isNotEmpty) prompt.writeln('- **Mecanismo Único:** ${ctx['mecanismoNome']}');
    if (ctx['connectedInfraName']!.isNotEmpty) prompt.writeln('- **Infraestrutura:** ${ctx['connectedInfraName']}');
    if (ctx['sentence']!.isNotEmpty) prompt.writeln('- **Promessa:** ${ctx['sentence']}');
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln();
    prompt.writeln('## 📋 OS 9 PILARES DO NEGÓCIO AI-FIRST:');
    prompt.writeln('Entregue os textos refinados para os seguintes 9 campos de cadastro:');
    prompt.writeln('1. **Meu nicho:**');
    prompt.writeln('2. **Meu ICP:**');
    prompt.writeln('3. **Meu problema Nº 1:**');
    prompt.writeln('4. **Minha infraestrutura:**');
    prompt.writeln('5. **Meu mecanismo:**');
    prompt.writeln('6. **Minha promessa:**');
    prompt.writeln('7. **Meu setup (R\$):**');
    prompt.writeln('8. **Meu MRR (R\$):**');
    prompt.writeln('9. **Meta de clientes:**');
    prompt.writeln();
    prompt.writeln('## 🔍 VALIDAÇÃO DO AI-FIRST OFFER TEST:');
    prompt.writeln('Faça um diagnóstico rápido: a oferta possui alta probabilidade de sucesso, margem bruta acima de 75%, resolução de dor real e alavancagem de IA sem sobrecarregar horas manuais?');
    prompt.writeln();
    prompt.writeln('### 💡 FORMATO DE RESPOSTA OBRIGATÓRIO (SEM TEXTÕES):');
    prompt.writeln('- Liste os 9 campos prontos para preenchimento, com cada resposta em 1 única linha concisa.');
    prompt.writeln('- Valores em R\$ obrigatoriamente com ponto separador de milhar (ex.: R\$ 2.000, R\$ 10.000).');
    prompt.writeln('- Diagnóstico do Offer Test em no máximo 2 linhas compactas.');

    _copyToClipboard(prompt.toString(), 'Perguntas de AI-First copiadas! Cole no mesmo chat da IA.', color: const Color(0xFF34D399));
  }

  void _copyPlansAiPrompt() {
    final ctx = _getOfferContext();
    final prompt = StringBuffer();
    prompt.writeln('# 📦 ARQUITETURA DE PLANOS DA OFERTA (DIY / DWY / DFY)');
    prompt.writeln('No mesmo chat e contexto anterior da oferta, vamos estruturar os **Planos Multi-Níveis da Oferta** para permitir ancoragem de preço e atender diferentes perfis de clientes:');
    prompt.writeln();
    prompt.writeln('## 📌 CONTEXTO ATIVO:');
    prompt.writeln('- **Oferta Comercial:** ${ctx['offerName']}');
    prompt.writeln('- **Nicho / Segmento:** ${ctx['nomeNicho']}');
    if (ctx['mecanismoNome']!.isNotEmpty) prompt.writeln('- **Mecanismo Único:** ${ctx['mecanismoNome']}');
    if (ctx['sentence']!.isNotEmpty) prompt.writeln('- **Promessa:** ${ctx['sentence']}');
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln();
    prompt.writeln('## 📋 ESTRUTURE OS 3 NÍVEIS DE PLANO:');
    prompt.writeln('Para cada um dos 3 modelos (DIY, DWY e DFY), forneça:');
    prompt.writeln('- **Nome do Plano**');
    prompt.writeln('- **Modelo de Entrega:** DIY (Faça você mesmo), DWY (Faça com você) ou DFY (Feito para você)');
    prompt.writeln('- **Preço de Implementação (Setup R\$)**');
    prompt.writeln('- **Mensalidade (MRR R\$)**');
    prompt.writeln('- **Headline do Plano** (Frase de chamada em 1 linha)');
    prompt.writeln('- **O que está incluído** (Lista de 3 a 5 entregáveis/benefícios)');
    prompt.writeln();
    prompt.writeln('### 1. PLANO DIY (Do It Yourself):');
    prompt.writeln('- Opção de entrada / capacitação / autoatendimento.');
    prompt.writeln();
    prompt.writeln('### 2. PLANO DWY (Done With You):');
    prompt.writeln('- Plano recomendado (Core): Implementação guiada + mentoria + sistema configurado.');
    prompt.writeln();
    prompt.writeln('### 3. PLANO DFY (Done For You):');
    prompt.writeln('- Plano VIP / Full Service: Chave na mão, tudo implementado e gerido por nós.');
    prompt.writeln();
    prompt.writeln('### 💡 FORMATO DE RESPOSTA OBRIGATÓRIO (SEM TEXTÕES):');
    prompt.writeln('- Estruture cada plano de forma compacta (Nome, Modelo, Setup, MRR, Headline em 1 linha e 3 bullets de entregáveis rápidos).');
    prompt.writeln('- Todos os valores monetários com ponto separador de milhar (ex.: Setup: R\$ 3.000, Mensalidade: R\$ 1.500).');

    _copyToClipboard(prompt.toString(), 'Perguntas de Planos copiadas! Cole no mesmo chat da IA.', color: const Color(0xFF38BDF8));
  }

  Future<void> _autoSalvar({bool silent = true}) async {
    final nameText = _fields['name']!.text.trim();
    if (_currentOfferId == null && nameText.isEmpty && _computedSentence().isEmpty) {
      return;
    }

    if (mounted) setState(() => _saving = true);
    try {
      List<String> list(String value) => value
          .split(RegExp(r'[\n,;]+'))
          .map((v) => v.trim())
          .where((v) => v.isNotEmpty)
          .toList();

      final deliverablesList = _deliverableControllers
          .map((c) => c.text.trim())
          .where((s) => s.isNotEmpty)
          .toList();

      final oneSentenceData = {
        // Preserva chaves que este editor não mostra (ex.: client_page).
        ...widget.offer.oneSentenceOffer,
        'target': _fields['target']!.text.trim(),
        'problem': _fields['problem']!.text.trim(),
        'mechanism': _fields['mechanism']!.text.trim(),
        'result': _fields['result']!.text.trim(),
        'old_method': _fields['old_method']!.text.trim(),
        'sentence': _computedSentence(),
        'value_equation': {
          'problem_eliminated': _fields['problem_eliminated']!.text.trim(),
          'result_created': _fields['result_created']!.text.trim(),
          'financial_impact': _fields['financial_impact']!.text.trim(),
          'why_now': _fields['why_now']!.text.trim(),
        },
        'monetization': {
          'setup_fee': _fields['setup_fee']!.text.trim(),
          'fulfillment_cost': _fields['fulfillment_cost']!.text.trim(),
          'target_cac': _fields['target_cac']!.text.trim(),
          'management_retainer': _fields['management_retainer']!.text.trim(),
          'gross_margin': _fields['gross_margin']!.text.trim(),
        },
        'roi_logic': {
          'results_to_breakeven': _fields['results_to_breakeven']!.text.trim(),
          'new_client_value': _fields['new_client_value']!.text.trim(),
          'problem_value': _fields['problem_value']!.text.trim(),
          'why_obvious': _fields['why_obvious']!.text.trim(),
        },
        'meta_math': {
          'setup_medio': _fields['setup_medio']!.text.trim(),
          'mrr_medio': _fields['mrr_medio']!.text.trim(),
          'novos_clientes': _fields['novos_clientes']!.text.trim(),
          'clientes_recorrentes': _fields['clientes_recorrentes']!.text.trim(),
        },
        'ai_first': {
          'meu_nicho': _fields['meu_nicho']!.text.trim(),
          'meu_icp': _fields['meu_icp']!.text.trim(),
          'meu_problema_1': _fields['meu_problema_1']!.text.trim(),
          'minha_infraestrutura': _fields['minha_infraestrutura']!.text.trim(),
          'meu_mecanismo': _fields['meu_mecanismo']!.text.trim(),
          'minha_promessa': _fields['minha_promessa']!.text.trim(),
          'meu_setup': _fields['meu_setup']!.text.trim(),
          'meu_mrr': _fields['meu_mrr']!.text.trim(),
          'meta_clientes': _fields['meta_clientes']!.text.trim(),
          'checklist': _aiFirstChecklist,
        },
      };

      var headline = _fields['headline']!.text.trim();
      if (headline.isEmpty && _computedSentence().isNotEmpty) {
        headline = _computedSentence();
      }
      if (headline.length > 255) {
        headline = headline.substring(0, 255).trim();
      }

      var expandedPromise = _fields['expanded_promise']!.text.trim();
      if (expandedPromise.isEmpty && _computedSentence().isNotEmpty) {
        expandedPromise = _computedSentence();
      }

      var guarantee = _fields['guarantee']!.text.trim();
      if (guarantee.length > 255) {
        guarantee = guarantee.substring(0, 255).trim();
      }

      var name = _fields['name']!.text.trim();
      if (name.length > 160) {
        name = name.substring(0, 160).trim();
      }
      if (name.isEmpty) {
        name = 'Oferta Comercial';
      }

      var positioning = _fields['positioning']!.text.trim();
      if (positioning.length > 1000) {
        positioning = positioning.substring(0, 1000).trim();
      }

      var personality = _fields['personality']!.text.trim();
      if (personality.length > 1000) {
        personality = personality.substring(0, 1000).trim();
      }

      final savedId = await ref.read(businessRepositoryProvider).salvar('offer', {
        if (_currentOfferId != null && _currentOfferId!.isNotEmpty) 'id': _currentOfferId,
        'name': name,
        'description': _fields['description']!.text.trim(),
        'category': _fields['category']!.text.trim().isNotEmpty ? _fields['category']!.text.trim() : 'Oferta',
        'positioning': positioning,
        'personality': personality,
        'headline': headline,
        'expanded_promise': expandedPromise,
        'price': widget.offer.price,
        'pricing_model': _pricingModel.isNotEmpty ? _pricingModel : 'recorrente_mensal',
        'plans': _plans(),
        'deliverables': deliverablesList.isNotEmpty ? deliverablesList : list(_fields['deliverables']!.text),
        'guarantee': guarantee,
        'bonuses': list(_fields['bonuses']!.text),
        'status': _status.isNotEmpty ? _status : 'ativa',
        'notes': widget.offer.notes,
        'market_id': _marketId != null && _marketId!.isNotEmpty ? _marketId : null,
        'infrastructure_id': _infrastructureId != null && _infrastructureId!.isNotEmpty ? _infrastructureId : null,
        'one_sentence_offer': oneSentenceData,
      }, id: _currentOfferId);

      _currentOfferId = savedId;
      _lastSaved = DateTime.now();
      ref.invalidate(businessProvider);

      if (!silent && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                SizedBox(width: 8),
                Text('Oferta salva com sucesso!'),
              ],
            ),
            backgroundColor: Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
        _fechar();
      }
    } catch (e) {
      debugPrint('[AutoSave Offer] Erro: $e');
      if (!silent && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao salvar oferta: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _fechar() {
    _autoSaveTimer?.cancel();
    if (context.canPop()) {
      context.pop(_currentOfferId);
    } else {
      context.go('/alinhamento/business');
    }
  }

  Widget _text(
    String key,
    String label, {
    String? hint,
    int maxLines = 1,
    ValueChanged<String>? onChanged,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: _fields[key],
          maxLines: maxLines,
          onChanged: onChanged,
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
          ),
        ),
      );

  Widget _buildSectionAiBanner({
    required String title,
    required String description,
    required VoidCallback onCopy,
    Color color = const Color(0xFF34D399),
    IconData icon = Icons.auto_awesome_rounded,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1420),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              color: color,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: alnText(
                    11,
                    weight: FontWeight.w800,
                    color: color,
                  ).copyWith(letterSpacing: 1.1),
                ),
                const SizedBox(height: 3),
                Text(
                  description,
                  style: alnText(12, color: kAlnTextSec),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            onPressed: onCopy,
            icon: const Icon(Icons.copy_rounded, size: 15),
            label: const Text('Copiar perguntas para IA'),
            style: FilledButton.styleFrom(
              backgroundColor: color,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiPromptBanner() {
    return _buildSectionAiBanner(
      title: 'CRIAÇÃO DA PROMESSA (MAD-LIBS) · MESMO CHAT',
      description: 'Gere opções da promessa central no framework \$100M Offers baseando-se no nicho e no Mecanismo Único.',
      onCopy: _copyPromiseAiPrompt,
      color: const Color(0xFF34D399),
      icon: Icons.auto_awesome_rounded,
    );
  }

  // ── TAB A: A PROMESSA ──
  Widget _buildPromiseTab() {
    final sentence = _computedSentence();
    final hasInputs = _fields['target']!.text.isNotEmpty ||
        _fields['result']!.text.isNotEmpty ||
        _fields['mechanism']!.text.isNotEmpty ||
        _fields['old_method']!.text.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildAiPromptBanner(),
        const SizedBox(height: 16),

        // Live Preview da Promessa
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFF34D399).withValues(alpha: 0.16),
                const Color(0xFF0F1117),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: hasInputs ? const Color(0xFF34D399) : Colors.white24,
              width: 1.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.auto_awesome, color: Color(0xFF34D399), size: 16),
                  const SizedBox(width: 8),
                  Text(
                    'A PROMESSA CENTRAL (AO VIVO)',
                    style: alnText(11, weight: FontWeight.w900, color: const Color(0xFF34D399)),
                  ),
                  const Spacer(),
                  if (hasInputs)
                    TextButton.icon(
                      onPressed: () {
                        setState(() {
                          _fields['headline']!.text = sentence.length > 255
                              ? sentence.substring(0, 255).trim()
                              : sentence;
                          if (_fields['expanded_promise']!.text.trim().isEmpty) {
                            _fields['expanded_promise']!.text = sentence;
                          }
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Frase aplicada como Headline da Oferta!')),
                        );
                      },
                      icon: const Icon(Icons.copy_all, size: 14),
                      label: const Text('Usar como Headline'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                sentence.isNotEmpty ? sentence : 'Preencha os campos abaixo para gerar a promessa central automaticamente.',
                style: alnText(
                  15,
                  weight: FontWeight.w800,
                  color: hasInputs ? Colors.white : Colors.white70,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 4 Campos da Promessa Mad-Libs
        _text(
          'target',
          'Nós ajudamos (nicho / ICP):',
          hint: 'Ex.: clínicas odontológicas particulares',
          onChanged: (_) => setState(() {}),
        ),
        _text(
          'result',
          'a (resultado):',
          hint: r'Ex.: recuperarem de R$ 10.000 a R$ 30.000/mês em orçamentos de alto valor e reduzirem o no-show para menos de 10%',
          maxLines: 2,
          onChanged: (_) => setState(() {}),
        ),
        _text(
          'mechanism',
          'por meio do (mecanismo):',
          hint: 'Ex.: OdontoFlow OS™',
          onChanged: (_) => setState(() {}),
        ),
        _text(
          'old_method',
          'sem depender de (método antigo):',
          hint: 'Ex.: secretárias sobrecarregadas lembrarem de cobrar retorno no WhatsApp.',
          maxLines: 2,
          onChanged: (_) => setState(() {}),
        ),
        const Divider(color: Colors.white10, height: 24),
        _text('name', 'Nome da Oferta Comercial'),
        _text('category', 'Categoria'),
      ],
    );
  }

  // ── TAB B: EQUAÇÃO DE VALOR ──
  Widget _buildValueEquationTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionAiBanner(
          title: 'EQUAÇÃO DE VALOR (\$100M OFFERS) · MESMO CHAT',
          description: 'Gere a equação de valor: dor eliminada, resultado tangível criado, impacto financeiro e custo de inação.',
          onCopy: _copyValueEquationAiPrompt,
          color: const Color(0xFF6366F1),
          icon: Icons.functions_rounded,
        ),
        _text(
          'problem_eliminated',
          'Problema que eliminamos',
          hint: 'Qual a dor central, gargalo ou sangramento estancado definitivamente?',
          maxLines: 2,
        ),
        _text(
          'result_created',
          'Resultado que criamos',
          hint: 'O que passa a acontecer no dia a dia do cliente quando o sistema está ativo?',
          maxLines: 2,
        ),
        _text(
          'financial_impact',
          'Impacto financeiro potencial',
          hint: r'Ex.: Retorno esperado de R$ 10.000 a R$ 30.000/mês recuperados em orçamentos perdidos',
          maxLines: 2,
        ),
        _text(
          'why_now',
          'Por que isso importa agora?',
          hint: 'Qual o custo de inação e o que o cliente perde a cada semana adiando a decisão?',
          maxLines: 2,
        ),
      ],
    );
  }

  // ── TAB C: O QUE ELES GANHAM? ──
  Widget _buildWhatTheyGetTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionAiBanner(
          title: 'O QUE ELES GANHAM (ENTREGÁVEIS & GARANTIA) · MESMO CHAT',
          description: 'Estruture entregáveis centrados em valor e mecanismo, garantia irresistível e bônus de aceleração.',
          onCopy: _copyWhatTheyGetAiPrompt,
          color: const Color(0xFFF59E0B),
          icon: Icons.inventory_2_outlined,
        ),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Entregáveis Principais', style: alnText(13.5, weight: FontWeight.w800)),
            TextButton.icon(
              onPressed: _addEmptyDeliverable,
              icon: const Icon(Icons.add_circle_outline, size: 16, color: Color(0xFF34D399)),
              label: const Text('Adicionar campo vazio', style: TextStyle(color: Color(0xFF34D399))),
            ),
          ],
        ),
        const SizedBox(height: 8),

        for (var i = 0; i < _deliverableControllers.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _deliverableControllers[i],
                    decoration: InputDecoration(
                      labelText: 'Entregável ${i + 1}',
                      hintText: 'Ex.: Sistema OdontoFlow OS™ configurado e integrado com prontuário',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171), size: 18),
                  tooltip: 'Remover entregável',
                  onPressed: () => _removeDeliverable(i),
                ),
              ],
            ),
          ),

        const SizedBox(height: 12),
        const Divider(color: Colors.white10),
        const SizedBox(height: 12),
        _text('guarantee', 'Garantia (incondicional ou condicional)', maxLines: 2, hint: r'Ex.: 30 dias de garantia ou acompanhamento até os primeiros R$ 10.000 gerados'),
        _text('bonuses', 'Bônus de aceleração', maxLines: 2, hint: 'Ex.: Treinamento da equipe de recepção, Scripts de fechamento'),
      ],
    );
  }

  // ── TAB D: MONETIZAÇÃO ──
  Widget _buildMonetizationTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionAiBanner(
          title: 'MONETIZAÇÃO E UNIT ECONOMICS · MESMO CHAT',
          description: 'Defina setup fee, mensalidade recorrente (MRR), CAC alvo e margem bruta saudável.',
          onCopy: _copyMonetizationAiPrompt,
          color: const Color(0xFF10B981),
          icon: Icons.monetization_on_rounded,
        ),

        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<String>(
            initialValue: _pricingModel,
            decoration: const InputDecoration(labelText: 'Modelo de cobrança'),
            items: const [
              DropdownMenuItem(value: 'recorrente_mensal', child: Text('Recorrente mensal')),
              DropdownMenuItem(value: 'setup_mais_mensal', child: Text('Setup + mensalidade')),
              DropdownMenuItem(value: 'unico', child: Text('Pagamento único')),
              DropdownMenuItem(value: 'por_performance', child: Text('Por performance')),
            ],
            onChanged: (v) {
              setState(() => _pricingModel = v ?? 'recorrente_mensal');
              _scheduleAutoSave();
            },
          ),
        ),

        _text(
          'setup_fee',
          'Setup / Release Fee',
          hint: 'Ex.: R\$ 5.000 a R\$ 15.000 na contratação',
        ),
        _text(
          'fulfillment_cost',
          'Custo de fulfillment',
          hint: 'Custo estimado de servidores, APIs e horas técnicas para entrega',
        ),
        _text(
          'target_cac',
          'CAC-alvo',
          hint: 'Custo máximo aceitável para adquirir um cliente qualificado',
        ),
        _text(
          'management_retainer',
          'Management / Retainer (por mês)',
          hint: 'Ex.: R\$ 2.500/mês para sustentação, evolução e suporte contínuo',
        ),
        _text(
          'gross_margin',
          'Margem bruta estimada (%)',
          hint: 'Ex.: 75% a 85%',
        ),
      ],
    );
  }

  // ── TAB E: LÓGICA DE ROI ──
  Widget _buildRoiLogicTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionAiBanner(
          title: 'LÓGICA DE ROI (NO-BRAINER PITCH) · MESMO CHAT',
          description: 'Gere a conta matemática irrefutável de breakeven, valor do cliente e custo de não contratar.',
          onCopy: _copyRoiLogicAiPrompt,
          color: const Color(0xFF8B5CF6),
          icon: Icons.trending_up_rounded,
        ),

        _text(
          'results_to_breakeven',
          'Quantos clientes/resultados o cliente precisa gerar para recuperar o investimento?',
          hint: 'Ex.: Apenas 1 a 2 orçamentos de implante fechados já pagam o setup integralmente.',
          maxLines: 2,
        ),
        _text(
          'new_client_value',
          'Quanto vale um novo cliente para ele?',
          hint: 'Ex.: LTV médio de R\$ 4.500 por paciente em tratamentos odontológicos.',
          maxLines: 2,
        ),
        _text(
          'problem_value',
          'Quanto vale o problema que estamos resolvendo?',
          hint: 'Ex.: A clínica perde de R\$ 15.000 a R\$ 40.000/mês em orçamentos sem acompanhamento.',
          maxLines: 2,
        ),
        _text(
          'why_obvious',
          'Por que o investimento é economicamente óbvio?',
          hint: 'Ex.: O sistema custa menos de 10% do dinheiro que a clínica já perde todo mês na mesa.',
          maxLines: 2,
        ),
      ],
    );
  }

  // ── TAB F: METAS ──
  Widget _buildMetasTab() {
    final setupMedio = double.tryParse(_fields['setup_medio']!.text.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 3000.0;
    final mrrMedio = double.tryParse(_fields['mrr_medio']!.text.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 1200.0;
    final novos = int.tryParse(_fields['novos_clientes']!.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 2;
    final recorrentes = int.tryParse(_fields['clientes_recorrentes']!.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 15;

    final totalSetup = novos * setupMedio;
    final totalMrr = recorrentes * mrrMedio;
    final totalReceita = totalSetup + totalMrr;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionAiBanner(
          title: 'METAS & MATEMÁTICA DO NEGÓCIO · MESMO CHAT',
          description: 'Desenhe a matemática do seu negócio AI-First. O R\$100K deixa de ser aspiração e vira conta.',
          onCopy: _copyMetasAiPrompt,
          color: const Color(0xFFA78BFA),
          icon: Icons.calculate_outlined,
        ),

        _text(
          'setup_medio',
          'Setup médio por cliente',
          hint: 'Ex.: 3000',
          onChanged: (_) => setState(() {}),
        ),
        _text(
          'mrr_medio',
          'MRR médio por cliente',
          hint: 'Ex.: 1200',
          onChanged: (_) => setState(() {}),
        ),
        _text(
          'novos_clientes',
          'Novos clientes / mês',
          hint: 'Ex.: 2',
          onChanged: (_) => setState(() {}),
        ),
        _text(
          'clientes_recorrentes',
          'Clientes recorrentes',
          hint: 'Ex.: 15',
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),

        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$novos novos clientes × R\$ ${setupMedio.toStringAsFixed(0)} de setup = R\$ ${totalSetup.toStringAsFixed(0)}',
                style: alnText(13.5, weight: FontWeight.w600, color: const Color(0xFFC4B5FD)),
              ),
              const SizedBox(height: 6),
              Text(
                '$recorrentes recorrentes × R\$ ${mrrMedio.toStringAsFixed(0)}/mês = R\$ ${totalMrr.toStringAsFixed(0)}',
                style: alnText(13.5, weight: FontWeight.w600, color: const Color(0xFFE9D5FF)),
              ),
              const Divider(color: Colors.white12, height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Resultado no cenário:', style: alnText(13, weight: FontWeight.w700, color: kAlnTextSec)),
                  Text(
                    'R\$ ${totalReceita.toStringAsFixed(0)} / mês',
                    style: alnText(18, weight: FontWeight.w900, color: const Color(0xFF34D399)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── TAB G: AI-FIRST ──
  Widget _buildAiFirstTab() {
    final validated = _aiFirstChecklist.values.where((v) => v).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionAiBanner(
          title: 'CONSOLIDAÇÃO AI-FIRST & TESTE DE OFERTA · MESMO CHAT',
          description: 'Consolide o One-Pager do negócio e valide os 19 critérios do The AI-First Offer Test.',
          onCopy: _copyAiFirstAiPrompt,
          color: const Color(0xFF34D399),
          icon: Icons.psychology_outlined,
        ),

        _text('meu_nicho', 'Meu nicho', hint: 'Ex.: clínicas odontológicas particulares'),
        _text('meu_icp', 'Meu ICP', hint: 'Ex.: donos de clínicas com mais de 3 cadeiras'),
        _text('meu_problema_1', 'Meu problema Nº 1', hint: 'Ex.: orçamentos perdidos sem follow-up'),
        _text('minha_infraestrutura', 'Minha infraestrutura', hint: 'Ex.: Infraestrutura OdontoFlow'),
        _text('meu_mecanismo', 'Meu mecanismo', hint: 'Ex.: OdontoFlow OS™'),
        _text('minha_promessa', 'Minha promessa', hint: 'Ex.: recuperar R\$ 10.000 a R\$ 30.000/mês'),
        _text('meu_setup', 'Meu setup', hint: 'Ex.: R\$ 5.000'),
        _text('meu_mrr', 'Meu MRR', hint: 'Ex.: R\$ 1.500/mês'),
        _text('meta_clientes', 'Meta de clientes', hint: 'Ex.: 20 clínicas ativas'),
        const SizedBox(height: 12),
        const Divider(color: Colors.white12),
        const SizedBox(height: 12),

        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF0F0E17),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF261D3B)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('The AI-First Offer Test', style: alnText(15, weight: FontWeight.w800, color: Colors.white)),
                        const SizedBox(height: 2),
                        Text('Valide sua oferta antes de construir. Marque cada item honestamente.', style: alnText(11.5, color: kAlnTextSec)),
                      ],
                    ),
                  ),
                  Text('$validated / 19', style: alnText(12, weight: FontWeight.w800, color: const Color(0xFF34D399))),
                ],
              ),
              const SizedBox(height: 12),
              for (final q in kAiFirstChecklistQuestions)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Checkbox(
                        value: _aiFirstChecklist[q] == true,
                        activeColor: const Color(0xFF34D399),
                        checkColor: Colors.black,
                        onChanged: (val) {
                          setState(() {
                            _aiFirstChecklist[q] = val == true;
                          });
                          _scheduleAutoSave();
                        },
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          q,
                          style: alnText(12.5, color: _aiFirstChecklist[q] == true ? Colors.white : Colors.white70),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPlansTab() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSectionAiBanner(
            title: 'PLANOS DA OFERTA (DIY / DWY / DFY) · MESMO CHAT',
            description: 'Estruture os 3 níveis de planos para maximizar a conversão com ancoragem e upsell.',
            onCopy: _copyPlansAiPrompt,
            color: const Color(0xFF38BDF8),
            icon: Icons.layers_outlined,
          ),
          Row(
            children: [
              Expanded(child: Text('Planos da oferta (DIY / DWY / DFY)', style: alnText(14, weight: FontWeight.w800))),
              TextButton.icon(
                onPressed: _adicionarPlano,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Adicionar plano'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_planDrafts.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white12),
              ),
              child: Text(
                'Nenhum plano cadastrado. Crie os planos (DIY, DWY ou DFY) para estruturar a precificação.',
                style: alnText(12, color: kAlnTextSec),
              ),
            )
          else
            for (var index = 0; index < _planDrafts.length; index++) _planCard(index, _planDrafts[index]),
        ],
      );

  Widget _buildStatusTab() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Consumer(
            builder: (context, ref, _) {
              final marketsAsync = ref.watch(businessMarketsProvider);
              final rawMarkets = marketsAsync.asData?.value['markets'];
              final markets = (rawMarkets is List ? rawMarkets : []).whereType<Map>().toList();
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: DropdownButtonFormField<String?>(
                  initialValue: (_marketId != null && markets.any((m) => m['id'] == _marketId)) ? _marketId : null,
                  decoration: const InputDecoration(
                    labelText: 'Mercado conectado',
                    prefixIcon: Icon(Icons.public_rounded, size: 18),
                    hintText: 'Selecione o mercado ancorado a esta oferta',
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Nenhum mercado conectado (Geral)'),
                    ),
                    for (final m in markets)
                      DropdownMenuItem<String?>(
                        value: m['id']?.toString(),
                        child: Text('${m['name']}'),
                      ),
                  ],
                  onChanged: (v) {
                    setState(() => _marketId = v);
                    _scheduleAutoSave();
                  },
                ),
              );
            },
          ),
          Consumer(
            builder: (context, ref, _) {
              final bizAsync = ref.watch(businessProvider);
              final rawInfras = bizAsync.asData?.value.infrastructures ?? [];
              final infras = <BizInfra>[];
              final seenInfraIds = <String>{};
              for (final i in rawInfras) {
                if (seenInfraIds.add(i.id)) {
                  infras.add(i);
                }
              }
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: DropdownButtonFormField<String?>(
                  initialValue: (_infrastructureId != null && infras.any((i) => i.id == _infrastructureId)) ? _infrastructureId : null,
                  decoration: const InputDecoration(
                    labelText: 'Infraestrutura conectada',
                    prefixIcon: Icon(Icons.account_tree_outlined, size: 18),
                    hintText: 'Selecione a infraestrutura tecnológica vinculada a esta oferta',
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Nenhuma infraestrutura conectada (Geral)'),
                    ),
                    for (final i in infras)
                      DropdownMenuItem<String?>(
                        value: i.id,
                        child: Text(i.name.isNotEmpty ? i.name : 'Infraestrutura sem nome'),
                      ),
                  ],
                  onChanged: (v) {
                    setState(() {
                      _infrastructureId = v;
                      if (v != null) {
                        final chosen = infras.where((i) => i.id == v).firstOrNull;
                        if (chosen != null) {
                          if (_fields['mechanism']!.text.trim().isEmpty) {
                            final mecName = chosen.uniqueMechanismData['chosen_name']?.toString() ?? chosen.name;
                            if (mecName.isNotEmpty) {
                              _fields['mechanism']!.text = mecName;
                            }
                          }
                          if (_fields['target']!.text.trim().isEmpty) {
                            final nicheName = chosen.foundation.niche;
                            if (nicheName.isNotEmpty) {
                              _fields['target']!.text = nicheName;
                            }
                          }
                        }
                      }
                    });
                    _scheduleAutoSave();
                  },
                ),
              );
            },
          ),
          if (_infrastructureId != null) ...[
            Builder(
              builder: (context) {
                final ctx = _getOfferContext();
                final nicheName = ctx['nomeNicho'] ?? '';
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6366F1).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.auto_stories_rounded, color: Color(0xFF818CF8), size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Playbook do Nicho: ${nicheName.isNotEmpty ? nicheName : "Conectado"}',
                              style: alnText(12.5, weight: FontWeight.w700, color: Colors.white),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Pesquisa de mercado, gaps e arquitetura operacional de IA.',
                              style: alnText(11, color: kAlnTextSec),
                            ),
                          ],
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFF818CF8),
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.open_in_new_rounded, size: 14),
                        label: const Text('Abrir Playbook', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        onPressed: () {
                          context.go('/alinhamento/business?aba=14&nicheId=${Uri.encodeComponent(nicheName)}');
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
          _text('positioning', 'Posicionamento estratégico'),
          _text('personality', 'Personalidade e tom de voz da oferta'),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: DropdownButtonFormField<String>(
              initialValue: _status,
              decoration: const InputDecoration(labelText: 'Status da oferta'),
              items: const [
                DropdownMenuItem(value: 'ativa', child: Text('Ativa')),
                DropdownMenuItem(value: 'rascunho', child: Text('Rascunho')),
                DropdownMenuItem(value: 'pausada', child: Text('Pausada')),
                DropdownMenuItem(value: 'arquivada', child: Text('Arquivada')),
              ],
              onChanged: (v) {
                setState(() => _status = v ?? 'rascunho');
                _scheduleAutoSave();
              },
            ),
          ),
        ],
      );

  Widget _planCard(int index, _OfferPlanDraft plan) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF34D399).withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF34D399).withValues(alpha: 0.28)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Plano ${index + 1} · ${plan.model}',
                    style: alnText(12.5, weight: FontWeight.w800, color: const Color(0xFF6EE7B7)),
                  ),
                ),
                IconButton(
                  onPressed: () => _removerPlano(index),
                  tooltip: 'Remover plano',
                  icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFF87171)),
                ),
              ],
            ),
            TextField(controller: plan.name, decoration: const InputDecoration(labelText: 'Nome do plano')),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: plan.model,
              decoration: const InputDecoration(labelText: 'Modelo de entrega'),
              items: const [
                DropdownMenuItem(value: 'DIY', child: Text('DIY · Faça você mesmo')),
                DropdownMenuItem(value: 'DWY', child: Text('DWY · Faça com você')),
                DropdownMenuItem(value: 'DFY', child: Text('DFY · Feito para você')),
              ],
              onChanged: (value) {
                setState(() => plan.model = value ?? 'DIY');
                _scheduleAutoSave();
              },
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: plan.setupPrice,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Preço de implementação', prefixText: r'R$ '),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: plan.monthlyPrice,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Mensalidade', prefixText: r'R$ '),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(controller: plan.headline, decoration: const InputDecoration(labelText: 'Headline do plano')),
            const SizedBox(height: 8),
            TextField(
              controller: plan.bullets,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'O que está incluído',
                hintText: 'Um item por linha ou separado por ponto e vírgula',
              ),
            ),
          ],
        ),
      );

  Widget _tabChip(int index, String label, IconData icon) {
    final selected = _tab == index;
    const accent = Color(0xFF34D399);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => setState(() => _tab = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.18) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: selected ? Border.all(color: accent.withValues(alpha: 0.6)) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: selected ? accent : kAlnTextSec),
            const SizedBox(width: 7),
            Text(
              label,
              style: alnText(
                12,
                weight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? Colors.white : kAlnTextSec,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isNew = _currentOfferId == null || _currentOfferId!.isEmpty;
    final currentName = _fields['name']!.text.trim().isNotEmpty
        ? _fields['name']!.text.trim()
        : widget.offer.name;

    // Fallback assíncrono para recarregamento via URL / F5
    final biz = ref.watch(businessProvider).valueOrNull;
    if (biz != null && _currentOfferId != null && _fields['name']!.text.trim().isEmpty) {
      final found = biz.offers.where((o) => o.id == _currentOfferId).firstOrNull;
      if (found != null && found.name.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          if (_fields['name']!.text.trim().isEmpty) {
            setState(() => _populateFromOffer(found));
          }
        });
      }
    }

    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: kAlnSurface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          tooltip: 'Voltar',
          onPressed: _saving ? null : _fechar,
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF34D399).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.diamond_rounded, color: Color(0xFF34D399), size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      isNew
                          ? 'Nova Oferta Comercial'
                          : 'Editar Oferta · ${currentName.isNotEmpty ? currentName : 'Sem título'}',
                      style: alnText(16.5, weight: FontWeight.w800),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (_saving)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF34D399)),
                        ),
                        const SizedBox(width: 6),
                        Text('Salvando…', style: alnText(11.5, color: kAlnTextSec)),
                      ],
                    )
                  else if (_lastSaved != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.check_circle_outline_rounded, size: 13, color: Color(0xFF34D399)),
                        const SizedBox(width: 4),
                        Text('Salvo automaticamente', style: alnText(11.5, color: const Color(0xFF34D399))),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : _fechar,
            child: const Text('Cancelar', style: TextStyle(color: Colors.white70)),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton.icon(
              onPressed: _saving ? null : () => _autoSalvar(silent: false),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF34D399),
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
              icon: _saving
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                    )
                  : const Icon(Icons.check, size: 16),
              label: Text(
                _saving ? 'Salvando…' : 'Salvar Oferta',
                style: alnText(13, weight: FontWeight.w800, color: Colors.black),
              ),
            ),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: kAlnBorder),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Seletor Horizontal de Abas
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0B0D13),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF222634)),
                    ),
                    child: Row(
                      children: [
                        _tabChip(0, 'A promessa', Icons.format_quote_rounded),
                        _tabChip(1, 'Equação de valor', Icons.functions_rounded),
                        _tabChip(2, 'O que eles ganham?', Icons.inventory_2_outlined),
                        _tabChip(3, 'Monetização', Icons.monetization_on_outlined),
                        _tabChip(4, 'Lógica de ROI', Icons.trending_up_rounded),
                        _tabChip(5, 'Metas', Icons.calculate_outlined),
                        _tabChip(6, 'AI-First', Icons.psychology_outlined),
                        _tabChip(7, 'Planos (${_planDrafts.length})', Icons.layers_outlined),
                        _tabChip(8, 'Status', Icons.flag_outlined),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Conteúdo da Aba
                switch (_tab) {
                  1 => _buildValueEquationTab(),
                  2 => _buildWhatTheyGetTab(),
                  3 => _buildMonetizationTab(),
                  4 => _buildRoiLogicTab(),
                  5 => _buildMetasTab(),
                  6 => _buildAiFirstTab(),
                  7 => _buildPlansTab(),
                  8 => _buildStatusTab(),
                  _ => _buildPromiseTab(),
                },

                const SizedBox(height: 40),
              ],
            ),
          ),
        );
  }
}

class _OfferPlanDraft {
  final name = TextEditingController();
  final setupPrice = TextEditingController();
  final monthlyPrice = TextEditingController();
  final headline = TextEditingController();
  final bullets = TextEditingController();
  String model = 'DIY';

  _OfferPlanDraft();

  _OfferPlanDraft.fromMap(Map<String, dynamic> value) {
    name.text = '${value['name'] ?? ''}';
    model = '${value['model'] ?? 'DIY'}'.toUpperCase();
    if (!{'DIY', 'DWY', 'DFY'}.contains(model)) model = 'DIY';
    setupPrice.text = '${value['setup_price'] ?? 0}';
    monthlyPrice.text = '${value['monthly_price'] ?? 0}';
    headline.text = '${value['headline'] ?? ''}';
    final rawBullets = value['bullets'];
    if (rawBullets is List) {
      bullets.text = rawBullets.join('\n');
    } else {
      bullets.text = '${value['bullets'] ?? ''}';
    }
  }

  void attachListener(VoidCallback cb) {
    name.addListener(cb);
    setupPrice.addListener(cb);
    monthlyPrice.addListener(cb);
    headline.addListener(cb);
    bullets.addListener(cb);
  }

  Map<String, dynamic> toJson() {
    final rawBullets = bullets.text
        .split(RegExp(r'[\n;]+'))
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();

    return {
      'name': name.text.trim().isEmpty ? 'Plano' : name.text.trim(),
      'model': model,
      'setup_price': double.tryParse(setupPrice.text.replaceAll(',', '.')) ?? 0,
      'monthly_price': double.tryParse(monthlyPrice.text.replaceAll(',', '.')) ?? 0,
      'headline': headline.text.trim(),
      'bullets': rawBullets,
    };
  }

  void dispose() {
    name.dispose();
    setupPrice.dispose();
    monthlyPrice.dispose();
    headline.dispose();
    bullets.dispose();
  }
}
