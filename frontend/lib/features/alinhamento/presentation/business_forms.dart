import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/auth_service.dart';

import '../data/business.dart';
import '../data/business_market.dart';
import 'aln_page_widgets.dart' show alnInputDecoration;
import 'alinhamento_theme.dart';
import 'business_widgets.dart';
import 'business_foundation.dart';
import '../data/business_layers.dart';
import 'business_layers_editor.dart';
import 'business_architecture.dart';
import 'business_commercial.dart';
import 'business_infra_blueprint.dart';

final _capability = RegExp(r'^[a-z][a-z0-9_-]*(\.[a-z][a-z0-9_-]*)+$');
final _secretName = RegExp(r'^[A-Za-z0-9_.:/-]+$');
final _secretPrefix = RegExp(r'^(sk-|AIza|gsk_|xox[abp]-|ghp_|Bearer)');

List<String> parsePortas(String texto) => [
  for (final p in texto.split(RegExp(r'[,\s]+')))
    if (p.trim().isNotEmpty) p.trim().toLowerCase(),
];

/// Aceita "1500", "1500.50" e "1.500,50"; vazio vira 0. Retorna null quando inválido.
double? parseValor(String texto) {
  var t = texto.replaceAll('R\$', '').replaceAll(' ', '').trim();
  if (t.isEmpty) return 0;
  if (t.contains(',')) t = t.replaceAll('.', '').replaceAll(',', '.');
  final v = double.tryParse(t);
  return v == null || v < 0 ? null : v;
}

Widget bizField(
  TextEditingController c,
  String label, {
  String? hint,
  String? helper,
  int maxLines = 1,
  TextInputType? keyboard,
  String? Function(String?)? validator,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: TextFormField(
    controller: c,
    maxLines: maxLines,
    keyboardType: keyboard,
    style: alnText(14),
    validator: validator,
    decoration: alnInputDecoration(label: label, hint: hint).copyWith(
      helperText: helper,
      helperMaxLines: 3,
      helperStyle: alnText(11.5, color: kAlnTextSec),
    ),
  ),
);

Widget bizDropdown<T>({
  required String label,
  required T value,
  required List<T> items,
  required String Function(T) labelOf,
  required ValueChanged<T?>? onChanged,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: DropdownButtonFormField<T>(
    initialValue: value,
    isExpanded: true,
    dropdownColor: kAlnSurfaceAlt,
    style: alnText(14),
    decoration: alnInputDecoration(label: label),
    items: [for (final i in items) DropdownMenuItem(value: i, child: Text(labelOf(i)))],
    onChanged: onChanged,
  ),
);

class _Shell extends StatelessWidget {
  final String title, saveLabel;
  final GlobalKey<FormState> formKey;
  final List<Widget> children;
  final bool saving;
  final VoidCallback onSave;
  final Widget? leading;
  const _Shell({
    required this.title,
    required this.saveLabel,
    required this.formKey,
    required this.children,
    required this.saving,
    required this.onSave,
    this.leading,
  });

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: kAlnSurfaceAlt,
    title: Text(title, style: alnText(17, weight: FontWeight.w800)),
    content: SizedBox(
      width: 540,
      child: SingleChildScrollView(
        child: Form(
          key: formKey,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: children),
        ),
      ),
    ),
    actions: [
      ?leading,
      TextButton(onPressed: saving ? null : () => Navigator.pop(context), child: const Text('Cancelar')),
      FilledButton(
        style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
        onPressed: saving ? null : onSave,
        child: Text(saving ? 'Salvando…' : saveLabel),
      ),
    ],
  );
}

String? _obrigatorio(String? v, String msg) => (v ?? '').trim().isEmpty ? msg : null;

/// Cria/edita uma infraestrutura (stack). Na criação, já permite encaixar módulos do banco.
class BizInfraDialog extends ConsumerStatefulWidget {
  final BizInfra? infra;
  final List<BizModule> modules;
  const BizInfraDialog({super.key, this.infra, required this.modules});

  @override
  ConsumerState<BizInfraDialog> createState() => _BizInfraDialogState();
}

class _BizInfraDialogState extends ConsumerState<BizInfraDialog> {
  late final _flow = BizTransformationFlowDraft(
    BizTransformationFlow.fromJson(widget.infra?.transformationFlowData),
  );
  late final _aiUseCase = BizAiUseCaseDraft(
    BizAiUseCase.fromJson(widget.infra?.aiUseCaseData),
  );
  late final _uniqueMechanism = BizUniqueMechanismDraft(
    BizUniqueMechanism.fromJson(widget.infra?.uniqueMechanismData),
  );
  late final _techStack = BizTechStackDraft(
    BizTechStack.fromJson(widget.infra?.techStackData),
  );
  late final _coreAssets = BizCoreAssetsDraft(
    BizCoreAssets.fromJson(widget.infra?.coreAssetsData),
  );
  late final _clientVariables = BizClientVariablesDraft(
    widget.infra?.clientVariablesData,
  );
  late final _deploymentLogic = BizDeploymentLogicDraft(
    BizDeploymentLogic.fromJson(widget.infra?.deploymentLogicData),
  );
  late final _productizationTest = BizProductizationTestDraft(
    BizProductizationTest.fromJson(widget.infra?.productizationTestData),
  );
  late final _commercial = BizCommercialDraft(widget.infra?.commercial);
  late final _architecture = BizArchitectureDraft(widget.infra?.architecture);
  late final _layers = {
    for (final layer in bizLayers)
      layer.id: BizLayerDraft(widget.infra?.layers[layer.id]),
  };
  late final _foundation = BizFoundationDraft(
    widget.infra?.foundation,
    initialOfferId: widget.infra?.connectedOfferId,
  );
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.infra?.name);
  late final _client = TextEditingController(text: widget.infra?.client);
  late final _description = TextEditingController(text: widget.infra?.description);
  late final _revenue = TextEditingController(
    text: (widget.infra?.revenue ?? 0) > 0
        ? widget.infra!.revenue.toStringAsFixed(2).replaceAll('.', ',')
        : '',
  );
  late String _environment = widget.infra?.environment ?? 'producao';
  late String _status = widget.infra?.status ?? 'planejada';
  late final Set<String> _encaixar = widget.infra != null
      ? {}
      : {
          for (final layer in bizLayers)
            ...widget.modules
                .where((m) => m.isActive && m.layer == layer.id)
                .take(1)
                .map((m) => m.id),
        };
  int _selectedTab = 0;
  bool _saving = false;
  Timer? _autoSaveTimer;
  String? _currentInfraId;

  @override
  void initState() {
    super.initState();
    _currentInfraId = widget.infra?.id;
    _attachAutoSaveListeners();
  }

  void _attachAutoSaveListeners() {
    _flow.input.addListener(_scheduleAutoSave);
    _flow.intelligence.addListener(_scheduleAutoSave);
    _flow.automation.addListener(_scheduleAutoSave);
    _flow.action.addListener(_scheduleAutoSave);
    _flow.output.addListener(_scheduleAutoSave);

    _aiUseCase.aiRole.addListener(_scheduleAutoSave);
    _aiUseCase.automatedAction.addListener(_scheduleAutoSave);
    _aiUseCase.superiorMechanism.addListener(_scheduleAutoSave);

    _uniqueMechanism.chosenName.addListener(() {
      final umName = _uniqueMechanismName;
      if (umName.isNotEmpty && _name.text != umName) {
        _name.text = umName;
      }
      _scheduleAutoSave();
    });
    for (final opt in _uniqueMechanism.nameOptions) {
      opt.addListener(() {
        final umName = _uniqueMechanismName;
        if (umName.isNotEmpty && _uniqueMechanism.chosenName.text.trim().isEmpty && _name.text != umName) {
          _name.text = umName;
        }
        _scheduleAutoSave();
      });
    }

    _name.addListener(_scheduleAutoSave);
    _client.addListener(_scheduleAutoSave);
    _description.addListener(_scheduleAutoSave);
    _revenue.addListener(_scheduleAutoSave);

    for (final c in _foundation.controllers.values) {
      c.addListener(_scheduleAutoSave);
    }
  }

  String get _uniqueMechanismName {
    final name = _uniqueMechanism.chosenName.text.trim();
    if (name.isNotEmpty) {
      final suffix = _uniqueMechanism.chosenSuffix.trim();
      return suffix.isNotEmpty ? '$name $suffix' : name;
    }
    for (final opt in _uniqueMechanism.nameOptions) {
      if (opt.text.trim().isNotEmpty) return opt.text.trim();
    }
    return '';
  }

  void _scheduleAutoSave() {
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      _autoSalvar();
    });
  }

  Future<void> _autoSalvar({bool silent = true}) async {
    final nameText = _name.text.trim();
    final umName = _uniqueMechanismName;
    if (_currentInfraId == null && nameText.isEmpty && umName.isEmpty && _flow.input.text.trim().isEmpty) {
      return;
    }

    if (mounted) setState(() => _saving = true);
    final repo = ref.read(businessRepositoryProvider);
    try {
      final flowJson = _flow.toJson();
      final aiUseCaseJson = _aiUseCase.toJson();
      final uniqueMechanismJson = _uniqueMechanism.toJson();
      final techStackJson = _techStack.toJson();
      final coreAssetsJson = _coreAssets.toJson();
      final clientVariablesJson = _clientVariables.toJson();
      final deploymentLogicJson = _deploymentLogic.toJson();
      final productizationTestJson = _productizationTest.toJson();

      final updatedPrimaryKpi = {
        ...?widget.infra?.primaryKpi,
        if (_foundation.connectedOfferId != null) 'offer_id': _foundation.connectedOfferId,
        'transformation_flow': flowJson,
        'ai_use_case': aiUseCaseJson,
        'unique_mechanism': uniqueMechanismJson,
        'tech_stack': techStackJson,
        'core_assets': coreAssetsJson,
        'client_variables': clientVariablesJson,
        'deployment_logic': deploymentLogicJson,
        'productization_test': productizationTestJson,
        if (_architecture.fields['front_office']?.text.trim().isNotEmpty == true)
          'front_office': _architecture.fields['front_office']!.text.trim(),
        if (_architecture.fields['back_office']?.text.trim().isNotEmpty == true)
          'back_office': _architecture.fields['back_office']!.text.trim(),
      };

      // O backend estrito em produção valida chaves exatas de AI_FIRST_ARCHITECTURE.
      // Chaves fora do contrato base são guardadas em primary_kpi para evitar rejeição HTTP 400.
      const allowedArchitectureKeys = {
        'version',
        'pattern',
        'outcome',
        'context',
        'decisions',
        'actions',
        'execution',
        'experience',
        'oversight',
        'measurement',
        'transformation_flow',
        'ai_use_case',
        'tech_stack',
        'core_assets',
        'client_variables',
        'deployment_logic',
        'productization_test',
        'unique_mechanism',
      };

      final rawArch = {
        ..._architecture.toJson(),
        'transformation_flow': flowJson,
        'ai_use_case': aiUseCaseJson,
        'unique_mechanism': uniqueMechanismJson,
        'tech_stack': techStackJson,
        'core_assets': coreAssetsJson,
        'client_variables': clientVariablesJson,
        'deployment_logic': deploymentLogicJson,
        'productization_test': productizationTestJson,
      };

      final updatedArchitecture = {
        for (final entry in rawArch.entries)
          if (allowedArchitectureKeys.contains(entry.key)) entry.key: entry.value,
      };

      final resolvedName = umName.isNotEmpty
          ? umName
          : (nameText.isNotEmpty
              ? nameText
              : (widget.infra?.name.isNotEmpty == true ? widget.infra!.name : 'Nova Infraestrutura'));

      final foundationData = _foundation.toJson();
      final rawMarket = foundationData['market']?.trim() ?? '';
      final rawNiche = foundationData['niche']?.trim() ?? '';
      final rawPains = foundationData['pains']?.trim() ?? '';
      final rawMechanism = foundationData['mechanism']?.trim() ?? '';
      final rawOfferDef = foundationData['offer_definition']?.trim() ?? '';

      final resolvedMarket = rawMarket.isNotEmpty
          ? rawMarket
          : (widget.infra?.foundation.values['market']?.isNotEmpty == true
              ? widget.infra!.foundation.values['market']!
              : 'Geral');

      final resolvedNiche = rawNiche.isNotEmpty
          ? rawNiche
          : (widget.infra?.foundation.values['niche']?.isNotEmpty == true
              ? widget.infra!.foundation.values['niche']!
              : 'Operação AI-First');

      final resolvedMechanism = umName.isNotEmpty
          ? umName
          : (rawMechanism.isNotEmpty
              ? rawMechanism
              : (widget.infra?.foundation.values['mechanism']?.isNotEmpty == true
                  ? widget.infra!.foundation.values['mechanism']!
                  : resolvedName));

      final resolvedPains = rawPains.isNotEmpty
          ? rawPains
          : (widget.infra?.foundation.values['pains']?.isNotEmpty == true
              ? widget.infra!.foundation.values['pains']!
              : 'Gargalos manuais e perda de clientes');

      final resolvedOfferDef = rawOfferDef.isNotEmpty
          ? rawOfferDef
          : (widget.infra?.foundation.values['offer_definition']?.isNotEmpty == true
              ? widget.infra!.foundation.values['offer_definition']!
              : '$resolvedName · Oferta Comercial');

      // Mantém os controllers internos sincronizados
      if (_foundation.controllers['market']?.text.trim().isEmpty == true) {
        _foundation.controllers['market']?.text = resolvedMarket;
      }
      if (_foundation.controllers['niche']?.text.trim().isEmpty == true) {
        _foundation.controllers['niche']?.text = resolvedNiche;
      }
      _foundation.controllers['mechanism']?.text = resolvedMechanism;
      _foundation.controllers['pains']?.text = resolvedPains;
      _foundation.controllers['offer_definition']?.text = resolvedOfferDef;

      final id = await repo.salvar('infrastructure', {
        ...foundationData,
        'market': resolvedMarket,
        'niche': resolvedNiche,
        'mechanism': resolvedMechanism,
        'pains': resolvedPains,
        'offer_definition': resolvedOfferDef,
        'architecture': updatedArchitecture,
        'commercial': _commercial.toJson(),
        'layers': {
          for (final entry in _layers.entries) entry.key: entry.value.toJson(),
        },
        'name': resolvedName,
        'description': _description.text.trim(),
        'client': _client.text.trim(),
        'environment': _environment,
        'status': _status,
        'revenue': parseValor(_revenue.text) ?? 0,
        'primary_kpi': updatedPrimaryKpi,
      }, id: _currentInfraId);

      _currentInfraId = id;

      final connectedOfferId = _foundation.connectedOfferId;
      final previousOfferId = widget.infra?.connectedOfferId;
      final biz = ref.read(businessProvider).valueOrNull;

      if (connectedOfferId != null && connectedOfferId.isNotEmpty) {
        final targetOffer = biz?.offers.where((o) => o.id == connectedOfferId).firstOrNull;
        if (targetOffer != null && targetOffer.infrastructureId != id) {
          await repo.salvar('offer', {
            'id': targetOffer.id,
            'name': targetOffer.name,
            'infrastructure_id': id,
          });
        }
      }
      if (previousOfferId != null && previousOfferId != connectedOfferId) {
        final oldOffer = biz?.offers.where((o) => o.id == previousOfferId).firstOrNull;
        if (oldOffer != null && oldOffer.infrastructureId == widget.infra?.id) {
          await repo.salvar('offer', {
            'id': oldOffer.id,
            'name': oldOffer.name,
            'infrastructure_id': null,
          });
        }
      }

      if (_encaixar.isNotEmpty) {
        for (final m in widget.modules.where((m) => _encaixar.contains(m.id))) {
          await repo.salvar('connection', {
            'infrastructure_id': id,
            'module_id': m.id,
            'alias': m.name,
            'provider': m.provider == 'A definir' ? '' : m.provider,
            'endpoint': '',
            'instance': '',
            'model': '',
            'credential_ref': '',
            'notes': '',
            'status': 'configurando',
            'monthly_cost': 0,
          });
        }
        _encaixar.clear();
      }

      ref.invalidate(businessProvider);
    } catch (e) {
      debugPrint('[AutoSave Infra] Erro: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _fechar() async {
    _autoSaveTimer?.cancel();
    if (_name.text.trim().isNotEmpty || _flow.input.text.trim().isNotEmpty) {
      await _autoSalvar(silent: true);
    }
    if (mounted) Navigator.pop(context, _currentInfraId);
  }

  void _copyGrowthInfraAiPrompt() {
    final companyRow = ref.read(businessMarketsProvider).valueOrNull;
    final infraName = _name.text.trim().isNotEmpty
        ? _name.text.trim()
        : (widget.infra?.name.isNotEmpty == true ? widget.infra!.name : 'Infraestrutura de Crescimento de IA');

    MarketNiche? nicho;
    if (companyRow != null) {
      final infraId = _currentInfraId ?? widget.infra?.id;
      final rawMarkets = companyRow['markets'];
      final List<Map<String, dynamic>> marketsList = rawMarkets is List
          ? rawMarkets
              .whereType<Map>()
              .map((m) => Map<String, dynamic>.from(m))
              .toList()
          : const [];
      for (final m in marketsList) {
        final details = Map<String, dynamic>.from(m['details'] as Map? ?? const {});
        final structured = MarketStructuredData.fromDetails(details);
        for (final n in structured.niches) {
          if ((infraId != null && n.infrastructureIds.contains(infraId)) ||
              (_foundation.controllers['niche']?.text.trim().isNotEmpty == true &&
                  n.name.toLowerCase() == _foundation.controllers['niche']!.text.trim().toLowerCase())) {
            nicho = n;
            break;
          }
        }
        if (nicho != null) break;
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

    final nomeNicho = nicho?.name ?? _foundation.controllers['niche']?.text.trim() ?? infraName;
    final gapProblem = nicho?.gapAnalysis['problem_attack'] ?? '';
    final gapMoment = nicho?.gapAnalysis['problem_moment'] ?? '';
    final gapLoss = nicho?.gapAnalysis['problem_loss'] ?? '';
    final moneyWhere = nicho?.moneyGap.ondeDinheiroPerdido ?? '';
    final moneyManual = nicho?.moneyGap.oQueDependeManual ?? '';
    final moneyExpensive = nicho?.moneyGap.problemaMaisCaro ?? '';
    final thesis = nicho?.opportunity.thesis ?? '';

    final prompt = StringBuffer();
    prompt.writeln('# 🚀 CONTINUAÇÃO DA PESQUISA COM IA — INFRAESTRUTURA DE CRESCIMENTO DE IA (AI GROWTH INFRASTRUCTURE)');
    prompt.writeln('No mesmo chat e contexto das etapas anteriores de pesquisa de mercado (Market Data, Lacuna de Dinheiro, Oportunidade e Análise de Lacunas), agora vamos desenhar a arquitetura operacional da **Infraestrutura de Crescimento de IA** para este negócio:');
    prompt.writeln();
    prompt.writeln('## 📌 CONTEXTO INTEGRADO:');
    prompt.writeln('- **Nicho / Segmento:** $nomeNicho');
    if (gapProblem.isNotEmpty) {
      prompt.writeln('- **Problema Nº 1 a atacar:** $gapProblem');
    }
    if (gapMoment.isNotEmpty) {
      prompt.writeln('- **Momento da jornada onde ocorre:** $gapMoment');
    }
    if (gapLoss.isNotEmpty) {
      prompt.writeln('- **O que a empresa perde hoje:** $gapLoss');
    }
    if (moneyWhere.isNotEmpty) {
      prompt.writeln('- **Vazamento de dinheiro identificado:** $moneyWhere');
    }
    if (moneyManual.isNotEmpty) {
      prompt.writeln('- **Processos manuais críticos:** $moneyManual');
    }
    if (moneyExpensive.isNotEmpty) {
      prompt.writeln('- **Gargalo mais caro:** $moneyExpensive');
    }
    if (thesis.isNotEmpty) {
      prompt.writeln('- **Tese da oportunidade:** $thesis');
    }
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln();
    prompt.writeln('## 📋 PERGUNTAS E ESTRUTURAÇÃO PARA RESPONDER (FORMATO PRONTO PARA PREENCHER):');
    prompt.writeln();
    prompt.writeln('### 1. TRANSFORMATION FLOW (AS 5 ETAPAS DO FLUXO OPERACIONAL):');
    prompt.writeln('Estruture as 5 etapas da jornada contínua da IA para este nicho:');
    prompt.writeln('1.1. **ENTRADA (Trigger / Ponto de Partida):** Qual é o evento ou gatilho exato que aciona a infraestrutura? (Ex: lead mandou mensagem no WhatsApp, formulário preenchido, status do CRM alterado, check-in realizado)');
    prompt.writeln('1.2. **INTELIGÊNCIA (Cognição / IA):** O que a IA analisa, classifica ou decide nesse instante? (Ex: identifica intenção de compra, extrai dados de prontuário/áudio, classifica objeção de preço vs tempo, avalia urgência)');
    prompt.writeln('1.3. **AUTOMAÇÃO (Régua e Cadência):** Quais réguas e cadências automáticas são executadas sem intervenção humana? (Ex: régua de follow-up D+1, D+3, D+7, lembrete 2h antes, disparo de webhook)');
    prompt.writeln('1.4. **AÇÃO (Intervenção Prática e Entrega):** Qual é a entrega prática final para o cliente ou para a equipe? (Ex: mensagem personalizada no WhatsApp oficial com link de agendamento, briefing pronto para o especialista fechar a venda)');
    prompt.writeln('1.5. **RESULTADO (Métrica de Sucesso e Impacto):** Qual resultado financeiro e operacional tangível essa sequência entrega ao negócio? (Ex: aumento de 30% no comparecimento, recuperação de 15 a 20 orçamentos perdidos/mês, resposta em menos de 1 minuto)');
    prompt.writeln();
    prompt.writeln('### 2. CASO DE USO DE IA (AI USE CASE):');
    prompt.writeln('2.1. **Papel da IA no Fluxo:** Qual tarefa analítica e de tomada de decisão a IA executa que sistemas normais não conseguem? (1 a 2 linhas)');
    prompt.writeln('2.2. **Ação Automatizada Superior:** Por que essa solução é mais eficiente, rápida e barata do que depender de atendimento manual? (1 a 2 linhas)');
    prompt.writeln('2.3. **Mecanismo Superior / Diferencial Único:** Qual o diferencial técnico que torna essa stack indispensável e difícil de copiar? (1 a 2 linhas)');
    prompt.writeln();
    prompt.writeln('### 3. C · TECH STACK (ESTRUTURA DAS 6 CAMADAS):');
    prompt.writeln('Para cada uma das 6 camadas da tela, indique se deve estar marcada [Sim/Não] e cite 1 a 2 ferramentas ideais (1 linha cada):');
    prompt.writeln('- **CRM / System of Record:** [Sim / Não] + Ferramenta recomendada (ex: Kommo, HubSpot, RD Station, ActiveCampaign)');
    prompt.writeln('- **Automation:** [Sim / Não] + Motor de automação (ex: n8n, Make, Flowise)');
    prompt.writeln('- **Integrations:** [Sim / Não] + Gateways/APIs de mensageria e canais (ex: WhatsApp Cloud API, Evolution API, Z-API)');
    prompt.writeln('- **AI / Agent:** [Sim / Não] + Modelo de IA e framework (ex: OpenAI GPT-4o, Claude 3.5 Sonnet, CrewAI)');
    prompt.writeln('- **Data / Knowledge:** [Sim / Não] + Base vetorial/RAG (ex: Supabase pgvector, Pinecone, Qdrant)');
    prompt.writeln('- **Reporting:** [Sim / Não] + Painéis e relatórios (ex: Metabase, Looker Studio, relatórios nativos)');
    prompt.writeln();
    prompt.writeln('### 4. VALIDAÇÃO & EVIDÊNCIAS NO MERCADO:');
    prompt.writeln('4.1. **Proposta de valor já validada?** (Já foi testada e aprovada com clientes ou prospects reais? Responda [Sim / Não] + justificativa prática em 1 linha)');
    prompt.writeln('4.2. **Existe case ou evidência?** (Há números, métricas de antes/depois ou depoimento registrado? Responda [Sim / Não] + métrica ou case em 1 linha)');
    prompt.writeln();
    prompt.writeln('### 💡 FORMATO DE RESPOSTA OBRIGATÓRIO (SEM TEXTÕES):');
    prompt.writeln('- SEM TEXTÕES NEM EXPLICAÇÕES ACADÊMICAS: Responda em parágrafos únicos e ultra-compactos (1 a 2 linhas por etapa), direto ao ponto.');
    prompt.writeln('- Todos os valores monetários em R\$ com ponto separador de milhar (ex.: R\$ 2.000, R\$ 10.000).');
    prompt.writeln('- Prontos para preencher os campos de Entrada, Inteligência, Automação, Ação, Resultado, Caso de Uso, Tech Stack (C-Stack) e Validação.');

    Clipboard.setData(ClipboardData(text: prompt.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Perguntas da Infraestrutura de Crescimento de IA copiadas! Cole no mesmo chat da IA.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF8B5CF6),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Widget _buildAiPromptBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1420),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFA78BFA).withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFA78BFA).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: Color(0xFFA78BFA),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'DESENHO DE INFRAESTRUTURA COM IA · MESMO CHAT',
                  style: alnText(
                    11,
                    weight: FontWeight.w800,
                    color: const Color(0xFFA78BFA),
                  ).copyWith(letterSpacing: 1.1),
                ),
                const SizedBox(height: 3),
                Text(
                  'Copie as perguntas para desenhar as 5 etapas do Transformation Flow e o Caso de Uso de IA aproveitando as análises anteriores de mercado.',
                  style: alnText(12, color: kAlnTextSec),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            onPressed: _copyGrowthInfraAiPrompt,
            icon: const Icon(Icons.copy_rounded, size: 15),
            label: const Text('Copiar perguntas para IA'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF8B5CF6),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            ),
          ),
        ],
      ),
    );
  }

  void _copyUniqueMechanismAiPrompt() {
    final companyRow = ref.read(businessMarketsProvider).valueOrNull;
    final infraName = _uniqueMechanismName.isNotEmpty
        ? _uniqueMechanismName
        : (_name.text.trim().isNotEmpty
            ? _name.text.trim()
            : (widget.infra?.name.isNotEmpty == true ? widget.infra!.name : 'Mecanismo Único de IA'));

    MarketNiche? nicho;
    if (companyRow != null) {
      final infraId = _currentInfraId ?? widget.infra?.id;
      final rawMarkets = companyRow['markets'];
      final List<Map<String, dynamic>> marketsList = rawMarkets is List
          ? rawMarkets.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList()
          : const [];
      for (final m in marketsList) {
        final details = Map<String, dynamic>.from(m['details'] as Map? ?? const {});
        final structured = MarketStructuredData.fromDetails(details);
        for (final n in structured.niches) {
          if ((infraId != null && n.infrastructureIds.contains(infraId)) ||
              (_foundation.controllers['niche']?.text.trim().isNotEmpty == true &&
                  n.name.toLowerCase() == _foundation.controllers['niche']!.text.trim().toLowerCase())) {
            nicho = n;
            break;
          }
        }
        if (nicho != null) break;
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

    final nomeNicho = nicho?.name ?? _foundation.controllers['niche']?.text.trim() ?? infraName;
    final gapProblem = nicho?.gapAnalysis['problem_attack'] ?? '';
    final gapMoment = nicho?.gapAnalysis['problem_moment'] ?? '';
    final gapLoss = nicho?.gapAnalysis['problem_loss'] ?? '';
    final moneyWhere = nicho?.moneyGap.ondeDinheiroPerdido ?? '';
    final moneyManual = nicho?.moneyGap.oQueDependeManual ?? '';
    final moneyExpensive = nicho?.moneyGap.problemaMaisCaro ?? '';
    final thesis = nicho?.opportunity.thesis ?? '';

    final prompt = StringBuffer();
    prompt.writeln('# ⚡ CONTINUAÇÃO DA PESQUISA COM IA — MECANISMO ÚNICO (UNIQUE MECHANISM)');
    prompt.writeln('No mesmo chat e contexto das etapas anteriores de mercado e do Transformation Flow da infraestrutura de IA, agora vamos criar o **Mecanismo Único** proprietário para o nicho de **$nomeNicho**:');
    prompt.writeln();
    prompt.writeln('## 📌 CONTEXTO ATIVO:');
    prompt.writeln('- **Nicho / Segmento:** $nomeNicho');
    if (gapProblem.isNotEmpty) prompt.writeln('- **Gargalo / Problema Central:** $gapProblem');
    if (gapMoment.isNotEmpty) prompt.writeln('- **Momento da jornada:** $gapMoment');
    if (gapLoss.isNotEmpty) prompt.writeln('- **O que a empresa perde:** $gapLoss');
    if (moneyWhere.isNotEmpty) prompt.writeln('- **Vazamento de dinheiro:** $moneyWhere');
    if (moneyManual.isNotEmpty) prompt.writeln('- **Processos manuais:** $moneyManual');
    if (moneyExpensive.isNotEmpty) prompt.writeln('- **Problema mais caro:** $moneyExpensive');
    if (thesis.isNotEmpty) prompt.writeln('- **Tese:** $thesis');
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln();
    prompt.writeln('## 📋 PERGUNTAS E ESTRUTURAÇÃO DO MECANISMO ÚNICO:');
    prompt.writeln();
    prompt.writeln('### 1. OPÇÕES DE NOMES PROPRIETÁRIOS (GERE 5 NOMES FORTES):');
    prompt.writeln('Crie 5 opções de nomes comerciais memoráveis para o Mecanismo Único com sufixos de autoridade (ENGINE, SYSTEM, PROTOCOL, OS, METHOD ou FRAMEWORK) específicos para este nicho.');
    prompt.writeln();
    prompt.writeln('### 2. WHY IT\'S DIFFERENT? (DIFERENCIAIS TÉCNICOS):');
    prompt.writeln('2.1. **O que existe de novo nessa abordagem?** (O que esse mecanismo faz que nenhuma ferramenta comum ou agência do nicho faz — 1 a 2 linhas).');
    prompt.writeln('2.2. **O que torna a solução difícil de comparar diretamente?** (Por que o cliente não consegue comparar com um funcionário ou software genérico de R\$ 100/mês — 1 a 2 linhas).');
    prompt.writeln('2.3. **Por que não é só automação genérica?** (Qual inteligência cognitiva e decisão de negócio estão embutidas — 1 a 2 linhas).');
    prompt.writeln();
    prompt.writeln('### 3. ONE-LINER DO MECANISMO (PREENCHIMENTO EXATO DAS 5 LACUNAS):');
    prompt.writeln('Forneça o preenchimento exato para cada uma das 5 lacunas da frase-mestra da tela, seguido pela frase completa montada:');
    prompt.writeln('- **o mecanismo:** [Nome comercial forte com sufixo, ex: OdontoFlow ENGINE™]');
    prompt.writeln('- **o quê:** [O que o mecanismo utiliza tecnicamente em 2 a 4 palavras, ex: agentes conversacionais inteligentes]');
    prompt.writeln('- **input:** [Qual entrada ou ativo ocioso é transformado, ex: orçamentos parados e pacientes hesitantes]');
    prompt.writeln('- **resultado:** [Qual resultado final e tangível é gerado, ex: tratamentos fechados e cadeiras ocupadas]');
    prompt.writeln('- **método antigo:** [Qual jeito antigo ineficiente é eliminado, ex: secretárias sobrecarregadas lembrarem de cobrar no WhatsApp]');
    prompt.writeln();
    prompt.writeln('**Frase Completa Montada:**');
    prompt.writeln('> *"O [o mecanismo] utiliza [o quê] para transformar [input] em [resultado], sem depender de [método antigo]."*');
    prompt.writeln();
    prompt.writeln('### 💡 FORMATO DE RESPOSTA OBRIGATÓRIO (SEM TEXTÕES):');
    prompt.writeln('- SEM TEXTÕES: Responda em tópicos diretos e ultra-sintéticos (1 linha para cada campo).');
    prompt.writeln('- As 5 lacunas do One-liner separadas individualmente prontas para copiar e colar diretamente nas lacunas da tela.');
    prompt.writeln('- Todos os valores monetários em R\$ com ponto separador de milhar (ex.: R\$ 2.000, R\$ 10.000).');

    Clipboard.setData(ClipboardData(text: prompt.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Perguntas do Mecanismo Único copiadas! Cole no mesmo chat da IA.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFFA78BFA),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _copyProductizationAiPrompt() {
    final companyRow = ref.read(businessMarketsProvider).valueOrNull;
    final infraName = _uniqueMechanismName.isNotEmpty
        ? _uniqueMechanismName
        : (_name.text.trim().isNotEmpty
            ? _name.text.trim()
            : (widget.infra?.name.isNotEmpty == true ? widget.infra!.name : 'Infraestrutura de Crescimento de IA'));

    MarketNiche? nicho;
    if (companyRow != null) {
      final infraId = _currentInfraId ?? widget.infra?.id;
      final rawMarkets = companyRow['markets'];
      final List<Map<String, dynamic>> marketsList = rawMarkets is List
          ? rawMarkets.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList()
          : const [];
      for (final m in marketsList) {
        final details = Map<String, dynamic>.from(m['details'] as Map? ?? const {});
        final structured = MarketStructuredData.fromDetails(details);
        for (final n in structured.niches) {
          if ((infraId != null && n.infrastructureIds.contains(infraId)) ||
              (_foundation.controllers['niche']?.text.trim().isNotEmpty == true &&
                  n.name.toLowerCase() == _foundation.controllers['niche']!.text.trim().toLowerCase())) {
            nicho = n;
            break;
          }
        }
        if (nicho != null) break;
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

    final nomeNicho = nicho?.name ?? _foundation.controllers['niche']?.text.trim() ?? infraName;
    final gapProblem = nicho?.gapAnalysis['problem_attack'] ?? '';

    final prompt = StringBuffer();
    prompt.writeln('# 📦 CONTINUAÇÃO DA PESQUISA COM IA — PRODUTIZAÇÃO DA INFRAESTRUTURA (PRODUCTIZATION)');
    prompt.writeln('No mesmo chat e contexto anterior do nicho **$nomeNicho** e do Mecanismo Único, agora vamos transformar esta infraestrutura em um **produto escalável e padronizado (Produtização)**:');
    prompt.writeln();
    prompt.writeln('## 📌 CONTEXTO ATIVO:');
    prompt.writeln('- **Nicho / Segmento:** $nomeNicho');
    if (gapProblem.isNotEmpty) prompt.writeln('- **Gargalo Central:** $gapProblem');
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln();
    prompt.writeln('## 📋 PERGUNTAS E ESTRUTURAÇÃO DE PRODUTIZAÇÃO:');
    prompt.writeln();
    prompt.writeln('### 1. CORE ASSETS (SELEÇÃO DOS ATIVOS REAPROVEITÁVEIS DA TELA):');
    prompt.writeln('Para cada um dos 10 ativos abaixo, indique se deve estar marcado [Marcar: Sim / Não] e cite o que é construído de forma definitiva para este nicho (1 linha cada):');
    prompt.writeln('- **Estrutura do CRM:** [Sim / Não] — Pipeline padrão, fases e campos customizados configurados.');
    prompt.writeln('- **Workflows:** [Sim / Não] — Fluxos operacionais e transições de status prontas.');
    prompt.writeln('- **Automações:** [Sim / Não] — Gatilhos de webhook, réguas de mensagem e alertas.');
    prompt.writeln('- **Prompt Master:** [Sim / Não] — Prompt de sistema calibrado com tom de voz e regras de negócio.');
    prompt.writeln('- **AI Agent:** [Sim / Não] — Agente treinado para conversação, qualificação e agendamento.');
    prompt.writeln('- **Knowledge Base:** [Sim / Não] — Base vetorial/FAQ com dúvidas frequentes e regras de serviço.');
    prompt.writeln('- **Templates:** [Sim / Não] — Modelos de mensagens, scripts de abordagem e recuperação.');
    prompt.writeln('- **Integrações-base:** [Sim / Não] — Conexões de WhatsApp API, CRM, Typebot/n8n e gateway.');
    prompt.writeln('- **Dashboard / Reporting:** [Sim / Não] — Painel de métricas de conversão, no-show e faturamento.');
    prompt.writeln('- **SOPs / Checklists:** [Sim / Não] — Manuais operacionais de onboarding e suporte contínuo.');
    prompt.writeln();
    prompt.writeln('### 2. CLIENT VARIABLES (O QUE MUDA DE CLIENTE PARA CLIENTE?):');
    prompt.writeln('Mapeie de 4 a 6 parâmetros individuais e customizações essenciais que devem ser coletados e configurados para cada novo cliente específico na implantação.');
    prompt.writeln('Para cada variável, forneça o Nome e a Descrição nos moldes exatos dos campos da tela (prontos para clicar em "+ Adicionar variável" e colar):');
    prompt.writeln('- **Variável 1:**');
    prompt.writeln('  - **Nome da variável / Parâmetro:** [Ex.: Tom de voz e Persona da Marca]');
    prompt.writeln('  - **Descrição / O que coletar e onde entra no sistema:** [Ex.: Coletado no briefing de onboarding e injetado no Prompt Master do agente]');
    prompt.writeln('- **Variável 2:**');
    prompt.writeln('  - **Nome da variável / Parâmetro:** [Ex.: Catálogo de Serviços, Preços e Convênios]');
    prompt.writeln('  - **Descrição / O que coletar e onde entra no sistema:** [Ex.: Importado na tabela/CRM para o agente consultar via function calling em tempo real]');
    prompt.writeln('- **Variável 3:**');
    prompt.writeln('  - **Nome da variável / Parâmetro:** [Ex.: Chaves de API e Conexão de WhatsApp]');
    prompt.writeln('  - **Descrição / O que coletar e onde entra no sistema:** [Ex.: QR Code / Token da API oficial conectado no motor de automação (n8n/Evolution)]');
    prompt.writeln('- **Variável 4:**');
    prompt.writeln('  - **Nome da variável / Parâmetro:** [Ex.: Horários de Atendimento e Escala de Plantão]');
    prompt.writeln('  - **Descrição / O que coletar e onde entra no sistema:** [Ex.: Configurado no calendário integrado para bloqueio automático de slots]');
    prompt.writeln('- **Variável 5:**');
    prompt.writeln('  - **Nome da variável / Parâmetro:** [Ex.: Base de FAQs e Políticas de Cancelamento]');
    prompt.writeln('  - **Descrição / O que coletar e onde entra no sistema:** [Ex.: Documentos inseridos na Knowledge Base vetorial (RAG) para respostas precisas]');
    prompt.writeln();
    prompt.writeln('### 3. DEPLOY LOGIC (ESTEIRA PADRONIZADA DE IMPLANTAÇÃO):');
    prompt.writeln('Forneça o checklist/detalhes objetivos de execução para cada uma das 5 etapas da tela (1 a 2 linhas cada):');
    prompt.writeln('1. **Duplicar a estrutura-base:** [Checklist / Detalhes de Duplicar a estrutura-base]');
    prompt.writeln('2. **Inserir dados e contexto do cliente:** [Checklist / Detalhes de Inserir dados e contexto do cliente]');
    prompt.writeln('3. **Conectar contas e fontes de dados:** [Checklist / Detalhes de Conectar contas e fontes de dados]');
    prompt.writeln('4. **Configurar variáveis específicas:** [Checklist / Detalhes de Configurar variáveis específicas]');
    prompt.writeln('5. **Validar o funcionamento:** [Checklist / Detalhes de Validar o funcionamento]');
    prompt.writeln();
    prompt.writeln('### 4. PRODUCTIZATION TEST (GRAU DE PADRONIZAÇÃO E ESCALA):');
    prompt.writeln('- **Quanto pode ser padronizado?** Indique qual opção selecionar: [20% PADRÃO, 40% PADRÃO, 60% PADRÃO, 80% PADRÃO, 90%+ PADRÃO] com 1 linha de justificativa.');
    prompt.writeln('- **O que ainda impede essa infraestrutura de ser altamente replicável?** Descreva em 1 parágrafo compacto (2 a 3 linhas) os gargalos manuais, integrações frágeis ou dependências técnicas que ainda exigem intervenção humana antes da escala máxima.');
    prompt.writeln();
    prompt.writeln('### 💡 FORMATO DE RESPOSTA OBRIGATÓRIO (SEM TEXTÕES):');
    prompt.writeln('- SEM TEXTÕES NEM EXPLICAÇÕES ACADÊMICAS: Responda em tópicos curtos e objetivos (1 a 2 linhas por item).');
    prompt.writeln('- Indicação clara dos checkboxes para marcar em Core Assets [Sim / Não] e o percentual em Productization Test.');
    prompt.writeln('- Client Variables: forneça o Nome e a Descrição exatos de cada parâmetro, prontos para colar nos campos de cada variável.');
    prompt.writeln('- Textos prontos para colar diretamente nos campos de Deploy Logic e Productization Test.');

    Clipboard.setData(ClipboardData(text: prompt.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Perguntas de Produtização copiadas! Cole no mesmo chat da IA.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFFF59E0B),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Widget _buildMechanismPromptBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1420),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFA78BFA).withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFA78BFA).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: Color(0xFFA78BFA),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'CRIAÇÃO DO MECANISMO ÚNICO · MESMO CHAT',
                  style: alnText(
                    11,
                    weight: FontWeight.w800,
                    color: const Color(0xFFA78BFA),
                  ).copyWith(letterSpacing: 1.1),
                ),
                const SizedBox(height: 3),
                Text(
                  'Gere os 5 nomes proprietários, diferenciais competitivos e o one-liner do Mecanismo Único com base no mercado.',
                  style: alnText(12, color: kAlnTextSec),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            onPressed: _copyUniqueMechanismAiPrompt,
            icon: const Icon(Icons.copy_rounded, size: 15),
            label: const Text('Copiar perguntas para IA'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFA78BFA),
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductizationPromptBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1420),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.precision_manufacturing_rounded,
              color: Color(0xFFF59E0B),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PRODUTIZAÇÃO & REUTILIZAÇÃO · MESMO CHAT',
                  style: alnText(
                    11,
                    weight: FontWeight.w800,
                    color: const Color(0xFFF59E0B),
                  ).copyWith(letterSpacing: 1.1),
                ),
                const SizedBox(height: 3),
                Text(
                  'Defina os Core Assets (80-90% reutilizáveis), as Variáveis de cliente e a lógica de implantação rápida.',
                  style: alnText(12, color: kAlnTextSec),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            onPressed: _copyProductizationAiPrompt,
            icon: const Icon(Icons.copy_rounded, size: 15),
            label: const Text('Copiar perguntas para IA'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFF59E0B),
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    _flow.dispose();
    _aiUseCase.dispose();
    _uniqueMechanism.dispose();
    _coreAssets.dispose();
    _clientVariables.dispose();
    _deploymentLogic.dispose();
    _productizationTest.dispose();
    _commercial.dispose();
    _architecture.dispose();
    for (final layer in _layers.values) {
      layer.dispose();
    }
    _foundation.dispose();
    _name.dispose();
    _client.dispose();
    _description.dispose();
    _revenue.dispose();
    super.dispose();
  }

  Widget _buildTabButton(int index, IconData icon, String label) {
    final isSelected = _selectedTab == index;
    const accentColor = Color(0xFFA78BFA);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => setState(() => _selectedTab = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? accentColor.withValues(alpha: 0.18)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: isSelected
              ? Border.all(color: accentColor.withValues(alpha: 0.6))
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: isSelected ? accentColor : kAlnTextSec),
            const SizedBox(width: 7),
            Text(
              label,
              style: alnText(
                12,
                weight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? Colors.white : kAlnTextSec,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.infra == null;
    return Dialog.fullscreen(
      backgroundColor: kAlnBackground,
      child: Scaffold(
        backgroundColor: kAlnBackground,
        appBar: AppBar(
          backgroundColor: kAlnSurface,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.close_rounded, color: Colors.white),
            tooltip: 'Fechar',
            onPressed: _fechar,
          ),
          title: Row(
            children: [
              Text(
                isNew ? '🏗️ Nova infraestrutura' : '🏗️ Editar infraestrutura',
                style: alnText(17, weight: FontWeight.w800),
              ),
              if (!isNew && (widget.infra?.name.isNotEmpty ?? false)) ...[
                const SizedBox(width: 12),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: kAlnPrimary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: kAlnPrimary.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      widget.infra!.name,
                      overflow: TextOverflow.ellipsis,
                      style: alnText(
                        12,
                        color: kAlnPrimary,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          actions: [
            Container(
              margin: const EdgeInsets.symmetric(vertical: 12),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _saving
                    ? const Color(0xFF38BDF8).withValues(alpha: 0.12)
                    : const Color(0xFF10B981).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: _saving
                      ? const Color(0xFF38BDF8).withValues(alpha: 0.35)
                      : const Color(0xFF10B981).withValues(alpha: 0.35),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_saving)
                    const SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF38BDF8),
                      ),
                    )
                  else
                    const Icon(
                      Icons.cloud_done_rounded,
                      size: 14,
                      color: Color(0xFF10B981),
                    ),
                  const SizedBox(width: 6),
                  Text(
                    _saving ? 'Salvando…' : 'Salvo automático',
                    style: TextStyle(
                      color: _saving
                          ? const Color(0xFF38BDF8)
                          : const Color(0xFF10B981),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: IconButton(
                tooltip: 'Fechar',
                icon: const Icon(Icons.close_rounded, size: 20, color: Colors.white70),
                onPressed: _fechar,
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
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Seletor Horizontal de Abas (Estilo Playbook do Nicho)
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
                        _buildTabButton(0, Icons.auto_awesome_motion_rounded, 'Infraestrutura de Crescimento de IA'),
                        _buildTabButton(1, Icons.auto_awesome_rounded, 'Mecanismo único'),
                        _buildTabButton(2, Icons.precision_manufacturing_rounded, 'Produtização'),
                        _buildTabButton(3, Icons.hub_rounded, 'Conexões & Status'),
                        _buildTabButton(4, Icons.attach_money_rounded, 'Estrutura Comercial'),
                        _buildTabButton(5, Icons.account_tree_outlined, 'Arquitetura & Camadas'),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 18),

                // Conteúdo da Aba Selecionada
                if (_selectedTab == 0) ...[
                  _buildAiPromptBanner(),
                  const SizedBox(height: 14),
                  InfraAiGrowthInfrastructureTab(
                    flow: _flow,
                    aiUseCase: _aiUseCase,
                    techStack: _techStack,
                  ),
                ]
                    else if (_selectedTab == 1) ...[
                      _buildMechanismPromptBanner(),
                      const SizedBox(height: 14),
                      InfraUniqueMechanismTab(draft: _uniqueMechanism),
                    ]
                    else if (_selectedTab == 2) ...[
                      _buildProductizationPromptBanner(),
                      const SizedBox(height: 14),
                      InfraProductizationTab(
                        coreAssets: _coreAssets,
                        clientVariables: _clientVariables,
                        deploymentLogic: _deploymentLogic,
                        productizationTest: _productizationTest,
                        onCopyPrompt: _copyProductizationAiPrompt,
                      ),
                    ]
                    else if (_selectedTab == 3) ...[
                      _FormSectionCard(
                        title: 'Status e Operação',
                        subtitle:
                            'Nome sincronizado com o Mecanismo Único, ambiente e status ativo da stack.',
                        icon: Icons.tune_rounded,
                        accentColor: const Color(0xFF38BDF8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0F1420),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFFA78BFA).withValues(alpha: 0.35),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFA78BFA).withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Icon(
                                      Icons.auto_awesome_rounded,
                                      size: 18,
                                      color: Color(0xFFA78BFA),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'NOME DA STACK (MECANISMO ÚNICO)',
                                          style: alnText(
                                            10.5,
                                            weight: FontWeight.w800,
                                            color: const Color(0xFFA78BFA),
                                          ).copyWith(letterSpacing: 0.8),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          _uniqueMechanismName.isNotEmpty
                                              ? _uniqueMechanismName
                                              : (_name.text.trim().isNotEmpty
                                                  ? _name.text.trim()
                                                  : 'Defina o nome na aba "Mecanismo único"'),
                                          style: alnText(
                                            14,
                                            weight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: () => setState(() => _selectedTab = 1),
                                    icon: const Icon(Icons.edit_rounded, size: 14),
                                    label: const Text('Editar no Mecanismo'),
                                    style: TextButton.styleFrom(
                                      foregroundColor: const Color(0xFFA78BFA),
                                      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final wide = constraints.maxWidth > 500;
                                final envDropdown = bizDropdown<String>(
                                  label: 'Ambiente',
                                  value: _environment,
                                  items: bizEnvironments,
                                  labelOf: envLabel,
                                  onChanged: (v) {
                                    setState(() => _environment = v ?? _environment);
                                    _scheduleAutoSave();
                                  },
                                );
                                final statusDropdown = bizDropdown<String>(
                                  label: 'Status',
                                  value: _status,
                                  items: bizInfraStatuses,
                                  labelOf: infraStatusLabel,
                                  onChanged: (v) {
                                    setState(() => _status = v ?? _status);
                                    _scheduleAutoSave();
                                  },
                                );
                                if (wide) {
                                  return Row(
                                    children: [
                                      Expanded(child: envDropdown),
                                      const SizedBox(width: 14),
                                      Expanded(child: statusDropdown),
                                    ],
                                  );
                                }
                                return Column(
                                  children: [envDropdown, statusDropdown],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      _FormSectionCard(
                        title: 'Conexões de Mercado e Nicho',
                        subtitle:
                            'Selecione o mercado e nicho atendidos por esta infraestrutura de IA.',
                        icon: Icons.hub_rounded,
                        accentColor: kAlnPrimary,
                        child: BizFoundationFields(draft: _foundation),
                      ),
                    ]
                    else if (_selectedTab == 4)
                      _FormSectionCard(
                        title: 'Estrutura Comercial',
                        subtitle:
                            'Fee mensal base, valor de setup e regras de participação em resultado.',
                        icon: Icons.attach_money_rounded,
                        accentColor: const Color(0xFF10B981),
                        child: BizCommercialSection(draft: _commercial),
                      )
                    else ...[
                      _FormSectionCard(
                        title: 'Arquitetura de Sistemas',
                        subtitle:
                            'Canais de entrada, orquestrador, modelos de IA e integrações.',
                        icon: Icons.alt_route_rounded,
                        accentColor: const Color(0xFFF59E0B),
                        child: BizArchitecture(draft: _architecture),
                      ),
                      const SizedBox(height: 20),
                      _FormSectionCard(
                        title: 'Camadas da Infraestrutura',
                        subtitle:
                            'Módulos e conexões ativas organizados por camada de valor.',
                        icon: Icons.account_tree_outlined,
                        accentColor: const Color(0xFFA78BFA),
                        child: BizLayersEditor(drafts: _layers),
                      ),
                      if (isNew && widget.modules.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        _FormSectionCard(
                          title: 'Encaixar Módulos Agora',
                          subtitle:
                              'Selecione os módulos iniciais para esta infraestrutura.',
                          icon: Icons.extension_outlined,
                          accentColor: const Color(0xFFEC4899),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final m in widget.modules.where((m) => m.isActive))
                                    FilterChip(
                                      selected: _encaixar.contains(m.id),
                                      showCheckmark: false,
                                      avatar: Icon(
                                        kindIcon(m.kind),
                                        size: 16,
                                        color: kindColor(m.kind),
                                      ),
                                      label: Text(m.name),
                                      onSelected: (on) => setState(
                                        () => on
                                            ? _encaixar.add(m.id)
                                            : _encaixar.remove(m.id),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Cada módulo entra como "configurando"; ajuste instância, modelo e custo depois.',
                                style: alnText(11.5, color: kAlnTextSec),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],

                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          ),
        );
  }
}

class _FormSectionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final Widget child;

  const _FormSectionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: accentColor.withValues(alpha: 0.35),
                  ),
                ),
                child: Icon(icon, size: 17, color: accentColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: alnText(
                        15,
                        weight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(subtitle, style: alnText(12, color: kAlnTextSec)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: kAlnBorder),
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }
}

/// Encaixa (ou edita) um módulo do banco dentro de uma infraestrutura, com a configuração própria dela.
class BizConnectionDialog extends ConsumerStatefulWidget {
  final BizInfra infra;
  final List<BizModule> modules;
  final BizConnection? connection;
  final String? presetModuleId;

  /// Camada da infra onde o encaixe aparece. Vazio/nulo = camada do próprio módulo.
  final String? layer;
  const BizConnectionDialog({super.key, required this.infra, required this.modules, this.connection, this.presetModuleId, this.layer});

  @override
  ConsumerState<BizConnectionDialog> createState() => _BizConnectionDialogState();
}

class _BizConnectionDialogState extends ConsumerState<BizConnectionDialog> {
  final _form = GlobalKey<FormState>();
  late String _moduleId = widget.connection?.moduleId ?? widget.presetModuleId ?? widget.modules.first.id;
  late final _alias = TextEditingController(text: widget.connection?.alias ?? _module.name);
  late final _provider = TextEditingController(text: widget.connection?.provider ?? _defaultProvider(_module));
  late final _endpoint = TextEditingController(text: widget.connection?.endpoint);
  late final _instance = TextEditingController(text: widget.connection?.instance);
  late final _model = TextEditingController(text: widget.connection?.model);
  late final _credential = TextEditingController(text: widget.connection?.credentialRef);
  late final _notes = TextEditingController(text: widget.connection?.notes);
  late final _cost = TextEditingController(
    text: (widget.connection?.monthlyCost ?? 0) > 0 ? widget.connection!.monthlyCost.toStringAsFixed(2).replaceAll('.', ',') : '',
  );
  late String _status = widget.connection?.status ?? 'configurando';
  bool _saving = false;

  BizModule get _module => widget.modules.firstWhere((m) => m.id == _moduleId);
  static String _defaultProvider(BizModule m) => m.provider == 'A definir' ? '' : m.provider;

  @override
  void dispose() {
    for (final c in [_alias, _provider, _endpoint, _instance, _model, _credential, _notes, _cost]) {
      c.dispose();
    }
    super.dispose();
  }

  void _trocarModulo(String? id) {
    if (id == null || id == _moduleId) return;
    final anterior = _module;
    setState(() {
      _moduleId = id;
      if (_alias.text.trim().isEmpty || _alias.text == anterior.name) _alias.text = _module.name;
      if (_provider.text.trim().isEmpty || _provider.text == _defaultProvider(anterior)) _provider.text = _defaultProvider(_module);
    });
  }

  Future<void> _salvar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(businessRepositoryProvider).salvar('connection', {
        'infrastructure_id': widget.infra.id,
        'module_id': _moduleId,
        'alias': _alias.text.trim(),
        'provider': _provider.text.trim(),
        'endpoint': _endpoint.text.trim(),
        'instance': _instance.text.trim(),
        'model': _model.text.trim(),
        'credential_ref': _credential.text.trim(),
        'notes': _notes.text.trim(),
        'status': _status,
        'monthly_cost': parseValor(_cost.text) ?? 0,
        'layer': widget.layer ?? widget.connection?.layer ?? '',
      }, id: widget.connection?.id);
      ref.invalidate(businessProvider);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        avisoBiz(context, e);
      }
    }
  }

  Future<void> _desencaixar() async {
    if (!await confirmarBiz(context, 'Desencaixar "${widget.connection!.alias}" desta stack? O módulo continua no banco.', acao: 'Desencaixar')) return;
    setState(() => _saving = true);
    try {
      await ref.read(businessRepositoryProvider).remover('connection', widget.connection!.id);
      ref.invalidate(businessProvider);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        avisoBiz(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final kind = _module.kind;
    final editando = widget.connection != null;
    return _Shell(
      title: editando ? '🔌 Configurar encaixe' : '🔌 Encaixar módulo em ${widget.infra.name}',
      saveLabel: editando ? 'Salvar' : 'Encaixar',
      formKey: _form,
      saving: _saving,
      onSave: _salvar,
      leading: editando
          ? TextButton(
              onPressed: _saving ? null : _desencaixar,
              child: const Text('Desencaixar', style: TextStyle(color: Color(0xFFF87171))),
            )
          : null,
      children: [
        bizDropdown<String>(
          label: 'Módulo do banco',
          value: _moduleId,
          items: [for (final m in widget.modules) if (m.isActive || m.id == _moduleId) m.id],
          labelOf: (id) => widget.modules.firstWhere((m) => m.id == id).name,
          onChanged: editando ? null : _trocarModulo,
        ),
        bizField(_alias, 'Apelido nesta stack', validator: (v) => _obrigatorio(v, 'Informe um apelido.')),
        bizField(_provider, 'Provedor', hint: kind == 'ia' ? 'Ex.: Google, OpenAI, Anthropic' : 'Ex.: Evolution API'),
        if (kind == 'ia')
          bizField(_model, 'Modelo', hint: 'Ex.: gemini-3.5-flash-lite')
        else
          bizField(_instance, 'Instância', hint: 'Ex.: nome da instância do cliente'),
        bizField(
          _endpoint,
          'Endereço (URL)',
          hint: 'https://…',
          helper: 'HTTP ou HTTPS, sem usuário, senha ou parâmetros na URL.',
          keyboard: TextInputType.url,
          validator: (v) {
            final t = (v ?? '').trim();
            if (t.isEmpty) return null;
            final u = Uri.tryParse(t);
            final ok = u != null && ['http', 'https'].contains(u.scheme) && u.host.isNotEmpty && u.userInfo.isEmpty && !u.hasQuery && !u.hasFragment;
            return ok ? null : 'Use um endereço HTTP ou HTTPS válido.';
          },
        ),
        bizField(
          _credential,
          'Referência da credencial',
          hint: 'EVOLUTION_KEY_CLIENTE',
          helper: 'Só o NOME do segredo (cofre ou variável de ambiente). Nunca cole a chave aqui.',
          validator: (v) {
            final t = (v ?? '').trim();
            if (t.isEmpty) return null;
            return !_secretName.hasMatch(t) || _secretPrefix.hasMatch(t) ? 'Informe só o nome do segredo, nunca a chave.' : null;
          },
        ),
        bizDropdown<String>(
          label: 'Status do encaixe',
          value: _status,
          items: bizConnectionStatuses,
          labelOf: connectionStatusLabel,
          onChanged: (v) => setState(() => _status = v ?? _status),
        ),
        bizField(
          _cost,
          'Custo mensal (R\$)',
          hint: '0,00',
          keyboard: const TextInputType.numberWithOptions(decimal: true),
          validator: (v) => parseValor(v ?? '') == null ? 'Informe um valor válido.' : null,
        ),
        bizField(_notes, 'Notas', maxLines: 3),
      ],
    );
  }
}

/// Cadastra/edita um módulo reutilizável do banco. [idea] pré-preenche o formulário a partir de uma sugestão.
class _ModuleToolLink {
  final BizTool tool;
  String planId;
  String planName;
  double costMonthly;

  _ModuleToolLink({
    required this.tool,
    this.planId = '',
    this.planName = '',
    this.costMonthly = 0.0,
  });

  Map<String, dynamic> toJson() => {
    'tool_id': tool.id,
    'plan_id': planId,
    'plan_name': planName,
    'cost_monthly': costMonthly,
  };
}

/// Cadastra/edita um módulo reutilizável do banco e conecta ferramentas com seleção de planos para custos.
class BizModuleDialog extends ConsumerStatefulWidget {
  final String? presetLayer;
  final BizModule? module;
  final BizModuleIdea? idea;

  /// Infra dona de um módulo novo. Ao editar, vale o `product` do próprio módulo.
  final String product;
  const BizModuleDialog({super.key, this.module, this.idea, this.presetLayer, this.product = 'imobgrowth'});

  @override
  ConsumerState<BizModuleDialog> createState() => _BizModuleDialogState();
}

class _BizModuleDialogState extends ConsumerState<BizModuleDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.module?.name ?? widget.idea?.name);
  late final _provider = TextEditingController(text: widget.module?.provider ?? widget.idea?.provider);
  late final _version = TextEditingController(text: widget.module?.version ?? '1.0');
  late final _description = TextEditingController(text: widget.module?.description ?? widget.idea?.description);
  late final _provides = TextEditingController(text: (widget.module?.provides ?? widget.idea?.provides ?? const []).join(', '));
  late final _needs = TextEditingController(text: (widget.module?.needs ?? widget.idea?.needs ?? const []).join(', '));
  late final _deliverables = TextEditingController(text: (widget.module?.deliverables ?? const []).join('\n'));
  late String _coverUrl = widget.module?.coverUrl ?? '';
  late bool _active = widget.module?.isActive ?? true;
  late String _kind = widget.module?.kind ?? widget.idea?.kind ?? 'atendimento';
  late String _layer = widget.module?.layer ?? widget.presetLayer ?? layerForKind(_kind);
  List<_ModuleToolLink> _moduleTools = [];
  bool _initializedTools = false;
  bool _saving = false;
  bool _uploadingCover = false;

  Future<void> _escolherCapa() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 88, maxWidth: 1600);
    if (file == null) return;
    setState(() => _uploadingCover = true);
    try {
      final bytes = await file.readAsBytes();
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      final url = await ref.read(authServiceProvider).uploadFile(token: token, fileBytes: bytes, filename: file.name);
      if (mounted) setState(() => _coverUrl = url);
    } catch (e) {
      if (mounted) avisoBiz(context, 'Erro ao enviar a capa: $e');
    } finally {
      if (mounted) setState(() => _uploadingCover = false);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedTools) {
      _initializedTools = true;
      final allTools = ref.read(businessProvider).value?.tools ?? [];
      final currentTools = widget.module?.tools ?? [];
      _moduleTools = [
        for (final mt in currentTools)
          () {
            final fullTool = allTools.firstWhere((t) => t.id == mt.id, orElse: () => mt);
            return _ModuleToolLink(
              tool: fullTool,
              planId: mt.planId,
              planName: mt.planName,
              costMonthly: mt.costMonthly > 0 ? mt.costMonthly : (fullTool.activePlan?.price ?? fullTool.costMonthly),
            );
          }(),
      ];
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _provider, _version, _description, _provides, _needs, _deliverables]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _validarPortas(String? v) {
    final itens = parsePortas(v ?? '');
    if (itens.length > 12) return 'No máximo 12 capacidades.';
    return itens.every(_capability.hasMatch) ? null : 'Use o formato dominio.capacidade, separado por vírgula.';
  }

  Future<void> _salvar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(businessRepositoryProvider).salvar('module', {
        'name': _name.text.trim(),
        'kind': _kind,
        'layer': _layer,
        'description': _description.text.trim(),
        'provider': _provider.text.trim(),
        'version': _version.text.trim().isEmpty ? '1.0' : _version.text.trim(),
        'provides': parsePortas(_provides.text),
        'needs': parsePortas(_needs.text),
        'deliverables': [for (final l in _deliverables.text.split('\n')) if (l.trim().isNotEmpty) l.trim()],
        'cover_url': _coverUrl,
        'product': widget.module?.product ?? widget.product,
        'status': _active ? 'ativo' : 'inativo',
        'tools': [for (final t in _moduleTools) t.toJson()],
      }, id: widget.module?.id);
      ref.invalidate(businessProvider);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        avisoBiz(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) => _Shell(
    title: widget.module == null ? '🧩 Novo módulo' : '🧩 Editar módulo',
    saveLabel: widget.module == null ? 'Adicionar ao banco' : 'Salvar',
    formKey: _form,
    saving: _saving,
    onSave: _salvar,
    children: [
      _CoverPicker(url: _coverUrl, uploading: _uploadingCover, onPick: _escolherCapa, onClear: () => setState(() => _coverUrl = '')),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: kAlnPrimary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: kAlnPrimary.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            const Icon(Icons.apartment_rounded, size: 16, color: Color(0xFFC4B5FD)),
            const SizedBox(width: 8),
            Expanded(child: Text('Vinculado ao produto ImobGrowth', style: alnText(12.5, weight: FontWeight.w700, color: const Color(0xFFC4B5FD)))),
          ],
        ),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        value: _active,
        onChanged: (v) => setState(() => _active = v),
        title: Text(_active ? 'Módulo ativo' : 'Módulo desativado', style: alnText(13.5, weight: FontWeight.w700)),
        subtitle: Text(
          _active ? 'Disponível para conectar às infraestruturas.' : 'Não pode ser conectado a novas infraestruturas.',
          style: alnText(11.5, color: kAlnTextSec),
        ),
      ),
      bizDropdown<String>(label: 'Camada da infraestrutura', value: _layer, items: bizLayers.map((layer) => layer.id).toList(), labelOf: (id) => '${layerSpec(id).name} · ${layerSpec(id).purpose}', onChanged: (value) => setState(() => _layer = value ?? _layer)),
      bizField(_name, 'Nome do módulo', hint: 'Ex.: Atendimento · WhatsApp', validator: (v) => _obrigatorio(v, 'Dê um nome ao módulo.')),
      bizDropdown<String>(
        label: 'Tipo',
        value: _kind,
        items: bizKinds,
        labelOf: kindLabel,
        onChanged: (v) => setState(() => _kind = v ?? _kind),
      ),
      bizField(_provider, 'Provedor / tecnologia', hint: 'Ex.: Evolution API'),
      bizField(_version, 'Versão'),
      bizField(_description, 'Descrição', maxLines: 3),
      bizField(
        _deliverables,
        'Entregáveis do módulo',
        hint: 'Um por linha. Ex.: Mapa de mercado por bairro',
        helper: 'O que o cliente recebe de concreto com este módulo (até 30).',
        maxLines: 5,
      ),
      bizField(
        _provides,
        'Entrega (capacidades)',
        hint: 'canal.mensagens',
        helper: 'O que este módulo oferece à stack. Formato dominio.capacidade, separado por vírgula.',
        validator: _validarPortas,
      ),
      bizField(
        _needs,
        'Precisa de (capacidades)',
        hint: 'cerebro.resposta',
        helper: 'O que precisa estar encaixado na stack para este módulo operar.',
        validator: _validarPortas,
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Text('🛠️ Ferramentas & Planos (${_moduleTools.length})', style: alnText(14, weight: FontWeight.w800)),
          const Spacer(),
          Consumer(
            builder: (context, ref, _) {
              final allTools = ref.watch(businessProvider).value?.tools ?? [];
              final available = allTools.where((t) => !_moduleTools.any((mt) => mt.tool.id == t.id)).toList();
              if (available.isEmpty) {
                return Text(allTools.isEmpty ? 'Sem ferramentas' : 'Todas conectadas', style: alnText(11.5, color: kAlnTextSec));
              }
              return PopupMenuButton<BizTool>(
                color: kAlnSurfaceAlt,
                tooltip: 'Conectar ferramenta',
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.add_rounded, size: 16, color: Color(0xFF38BDF8)),
                      const SizedBox(width: 4),
                      Text('Conectar recurso / servidor', style: alnText(12, weight: FontWeight.w700, color: const Color(0xFF38BDF8))),
                    ],
                  ),
                ),
                itemBuilder: (_) => [
                  for (final t in available)
                    PopupMenuItem(
                      value: t,
                      child: Text('${t.category == 'servidor' ? '🖥️ ' : '🛠️ '}${t.name} ${t.provider.isNotEmpty ? '(${t.provider})' : ''}', style: alnText(13)),
                    ),
                ],
                onSelected: (tool) {
                  setState(() {
                    final ativo = tool.activePlan;
                    _moduleTools.add(_ModuleToolLink(
                      tool: tool,
                      planId: ativo?.id ?? '',
                      planName: ativo?.name ?? '',
                      costMonthly: ativo?.price ?? tool.costMonthly,
                    ));
                  });
                },
              );
            },
          ),
        ],
      ),
      const SizedBox(height: 6),
      if (_moduleTools.isEmpty)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: kAlnSurface, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white10)),
          child: Row(
            children: [
              const Icon(Icons.info_outline_rounded, size: 16, color: kAlnTextSec),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Conecte ferramentas (ex.: Claude, Higgsfield) para selecionar planos de preço e somar custos do módulo.',
                  style: alnText(12, color: kAlnTextSec),
                ),
              ),
            ],
          ),
        )
      else
        Column(
          children: [
            for (int i = 0; i < _moduleTools.length; i++)
              () {
                final link = _moduleTools[i];
                final t = link.tool;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: kAlnSurface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.2)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(t.category == 'servidor' ? Icons.dns_rounded : Icons.handyman_rounded, size: 16, color: t.category == 'servidor' ? const Color(0xFF00E5FF) : const Color(0xFF38BDF8)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${t.name} ${t.provider.isNotEmpty ? '· ${t.provider}' : ''}',
                                style: alnText(13, weight: FontWeight.w700),
                              ),
                            ),
                            Text(
                              '${brl(link.costMonthly)}/mês',
                              style: alnText(12.5, weight: FontWeight.w800, color: const Color(0xFF34D399)),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close_rounded, size: 16, color: Color(0xFFF87171)),
                              tooltip: 'Desconectar',
                              onPressed: () => setState(() => _moduleTools.removeAt(i)),
                            ),
                          ],
                        ),
                        if (t.plans.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Text('Plano:', style: alnText(11.5, color: kAlnTextSec, weight: FontWeight.w600)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                  decoration: BoxDecoration(
                                    color: kAlnSurfaceAlt,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: Colors.white12),
                                  ),
                                  child: DropdownButton<String>(
                                    value: link.planId.isNotEmpty && t.plans.any((p) => p.id == link.planId)
                                        ? link.planId
                                        : (t.activePlan?.id ?? t.plans.first.id),
                                    isExpanded: true,
                                    underline: const SizedBox(),
                                    dropdownColor: kAlnSurfaceAlt,
                                    style: alnText(12),
                                    items: [
                                      for (final p in t.plans)
                                        DropdownMenuItem(
                                          value: p.id,
                                          child: Text('${p.name} · ${brl(p.price)} (${p.billingCycle})'),
                                        ),
                                    ],
                                    onChanged: (selectedPlanId) {
                                      if (selectedPlanId == null) return;
                                      final plan = t.plans.firstWhere((p) => p.id == selectedPlanId);
                                      setState(() {
                                        link.planId = plan.id;
                                        link.planName = plan.name;
                                        link.costMonthly = plan.price;
                                      });
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }(),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text('Custo total das ferramentas: ', style: alnText(12, color: kAlnTextSec)),
                  Text(
                    brl(_moduleTools.fold(0.0, (acc, item) => acc + item.costMonthly)),
                    style: alnText(13, weight: FontWeight.w800, color: const Color(0xFF34D399)),
                  ),
                  Text('/mês', style: alnText(11, color: kAlnTextSec)),
                ],
              ),
            ),
          ],
        ),
      const SizedBox(height: 8),
    ],
  );
}

/// Seletor da imagem de capa do módulo (upload para o servidor; guarda só a URL).
class _CoverPicker extends StatelessWidget {
  final String url;
  final bool uploading;
  final VoidCallback onPick, onClear;
  const _CoverPicker({required this.url, required this.uploading, required this.onPick, required this.onClear});

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(14),
    onTap: uploading ? null : onPick,
    child: Container(
      height: 150,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnPrimary.withValues(alpha: 0.4)),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (url.isNotEmpty)
            Image.network(url, fit: BoxFit.cover, errorBuilder: (_, _, _) => const Center(child: Icon(Icons.broken_image_rounded, color: kAlnTextSec)))
          else
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.add_photo_alternate_rounded, size: 34, color: Color(0xFFC4B5FD)),
                const SizedBox(height: 8),
                Text('Adicionar imagem de capa', style: alnText(13, weight: FontWeight.w700)),
                Text('Aparece no topo do card do módulo', style: alnText(11.5, color: kAlnTextSec)),
              ],
            ),
          if (uploading) Container(color: Colors.black54, child: const Center(child: CircularProgressIndicator())),
          if (url.isNotEmpty && !uploading)
            Positioned(
              right: 8,
              top: 8,
              child: Row(
                children: [
                  _CoverBtn(icon: Icons.swap_horiz_rounded, tooltip: 'Trocar capa', onTap: onPick),
                  const SizedBox(width: 6),
                  _CoverBtn(icon: Icons.delete_outline_rounded, tooltip: 'Remover capa', onTap: onClear),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

class _CoverBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  const _CoverBtn({required this.icon, required this.tooltip, required this.onTap});

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.6), shape: BoxShape.circle),
        child: Icon(icon, size: 18, color: Colors.white),
      ),
    ),
  );
}

/// Pergunta o nome e replica a stack (módulos e modelos, sem instância, credencial ou receita).
Future<String?> clonarStack(BuildContext context, WidgetRef ref, BizInfra infra) async {
  final ctrl = TextEditingController(text: '${infra.name} (cópia)');
  final nome = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: kAlnSurfaceAlt,
      title: Text('📋 Clonar para outro cliente', style: alnText(17, weight: FontWeight.w800)),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Copia os módulos encaixados e seus modelos. Instância, credencial e receita ficam em branco para você preencher.',
              style: alnText(12.5, color: kAlnTextSec),
            ),
            const SizedBox(height: 12),
            TextField(controller: ctrl, autofocus: true, style: alnText(14), decoration: alnInputDecoration(label: 'Nome da nova stack')),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
          onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
          child: const Text('Clonar'),
        ),
      ],
    ),
  );
  ctrl.dispose();
  if (nome == null || nome.isEmpty) return null;
  try {
    final id = await ref.read(businessRepositoryProvider).clonar(infra.id, nome);
    ref.invalidate(businessProvider);
    return id;
  } catch (e) {
    if (context.mounted) avisoBiz(context, e);
    return null;
  }
}


/// Formulário de criação e edição de Ferramenta do Business, com gestão de planos e preços.
class BizToolDialog extends ConsumerStatefulWidget {
  final BizTool? tool;
  final String category;
  const BizToolDialog({super.key, this.tool, this.category = 'ferramenta'});

  @override
  ConsumerState<BizToolDialog> createState() => _BizToolDialogState();
}

class _BizToolDialogState extends ConsumerState<BizToolDialog> {
  late String _category;
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _provider;
  late final TextEditingController _costMonthly;
  late final TextEditingController _notes;
  String _pricingModel = 'mensal';
  late List<BizToolPlan> _plans;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final t = widget.tool;
    _category = t?.category ?? widget.category;
    _name = TextEditingController(text: t?.name ?? '');
    _provider = TextEditingController(text: t?.provider ?? '');
    _costMonthly = TextEditingController(text: t != null && t.costMonthly > 0 ? t.costMonthly.toStringAsFixed(2) : '');
    _notes = TextEditingController(text: t?.notes ?? '');
    _pricingModel = t?.pricingModel ?? 'mensal';
    _plans = [
      if (t != null)
        for (final p in t.plans)
          BizToolPlan(
            id: p.id,
            name: p.name,
            price: p.price,
            billingCycle: p.billingCycle,
            features: List<String>.from(p.features),
            isActive: p.isActive,
          ),
    ];
  }

  @override
  void dispose() {
    _name.dispose();
    _provider.dispose();
    _costMonthly.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _ativarPlano(int index) {
    setState(() {
      final selecionado = _plans[index];
      _plans = [
        for (int i = 0; i < _plans.length; i++)
          BizToolPlan(
            id: _plans[i].id,
            name: _plans[i].name,
            price: _plans[i].price,
            billingCycle: _plans[i].billingCycle,
            features: _plans[i].features,
            isActive: i == index,
          ),
      ];
      _costMonthly.text = selecionado.price.toStringAsFixed(2);
    });
  }

  void _removerPlano(int index) {
    setState(() {
      _plans.removeAt(index);
    });
  }

  Future<void> _abrirModalPlano({BizToolPlan? plano, int? index}) async {
    final nomeCtrl = TextEditingController(text: plano?.name ?? '');
    final precoCtrl = TextEditingController(text: plano != null && plano.price > 0 ? plano.price.toStringAsFixed(2) : '');
    final featuresCtrl = TextEditingController(text: plano?.features.join(', ') ?? '');
    String ciclo = plano?.billingCycle ?? 'mensal';
    bool ativo = plano?.isActive ?? (_plans.isEmpty);

    final resultado = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: kAlnSurfaceAlt,
          title: Text(
            plano == null
                ? (_category == 'servidor' ? '➕ Adicionar Configuração / Plano' : '➕ Adicionar Plano')
                : (_category == 'servidor' ? '✏️ Editar Configuração / Plano' : '✏️ Editar Plano'),
            style: alnText(16, weight: FontWeight.w800),
          ),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nomeCtrl,
                    style: alnText(14),
                    decoration: alnInputDecoration(
                      label: _category == 'servidor' ? 'Nome do plano / configuração' : 'Nome do plano',
                      hint: _category == 'servidor' ? 'Ex.: VPS 4GB · 2 vCPU, CPX21, t3.small' : 'Ex.: Pro, Plus, Team, API Tier 1',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: precoCtrl,
                    style: alnText(14),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: alnInputDecoration(label: r'Preço (R$)', hint: 'Ex.: 120.00'),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: ciclo,
                    dropdownColor: kAlnSurfaceAlt,
                    style: alnText(14),
                    decoration: alnInputDecoration(label: 'Ciclo de cobrança'),
                    items: const [
                      DropdownMenuItem(value: 'mensal', child: Text('Mensal')),
                      DropdownMenuItem(value: 'anual', child: Text('Anual')),
                      DropdownMenuItem(value: 'uso', child: Text('Por Uso / Créditos')),
                      DropdownMenuItem(value: 'unico', child: Text('Pagamento Único')),
                    ],
                    onChanged: (v) => setModalState(() => ciclo = v ?? 'mensal'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: featuresCtrl,
                    style: alnText(14),
                    decoration: alnInputDecoration(
                      label: _category == 'servidor' ? 'Especificações da máquina' : 'Recursos / Limites',
                      hint: _category == 'servidor' ? 'Ex.: 2 vCPU, 4GB RAM, 50GB NVMe, IP fixo' : 'Separados por vírgula',
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Plano ativo / em uso', style: alnText(13, weight: FontWeight.w700)),
                    subtitle: Text(
                      _category == 'servidor'
                          ? 'Define esta configuração como o custo ativo do servidor.'
                          : 'Define este plano como a precificação ativa da ferramenta.',
                      style: alnText(11, color: kAlnTextSec),
                    ),
                    value: ativo,
                    activeTrackColor: const Color(0xFF38BDF8),
                    onChanged: (v) => setModalState(() => ativo = v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF38BDF8)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Salvar Plano'),
            ),
          ],
        ),
      ),
    );

    if (resultado == true && mounted) {
      final nome = nomeCtrl.text.trim();
      if (nome.isEmpty) return;
      final preco = parseValor(precoCtrl.text) ?? 0.0;
      final features = parsePortas(featuresCtrl.text);

      final novoPlano = BizToolPlan(
        id: plano?.id ?? 'plan_${DateTime.now().millisecondsSinceEpoch}',
        name: nome,
        price: preco,
        billingCycle: ciclo,
        features: features,
        isActive: ativo,
      );

      setState(() {
        if (index != null && index >= 0 && index < _plans.length) {
          _plans[index] = novoPlano;
        } else {
          _plans.add(novoPlano);
        }
        if (ativo) {
          final idx = index ?? (_plans.length - 1);
          _ativarPlano(idx);
        }
      });
    }

    nomeCtrl.dispose();
    precoCtrl.dispose();
    featuresCtrl.dispose();
  }

  Future<void> _salvar() async {
    if (!_form.currentState!.validate()) return;
    final valor = parseValor(_costMonthly.text);
    if (valor == null) {
      avisoBiz(context, 'Informe um valor mensal válido em reais.');
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(businessRepositoryProvider).salvar('tool', {
        'category': _category,
        'cost_unit': widget.tool?.costUnit ?? 0,
        'unit_name': widget.tool?.unitName ?? '',
        'name': _name.text.trim(),
        'provider': _provider.text.trim(),
        'pricing_model': _pricingModel,
        'cost_monthly': valor,
        'notes': _notes.text.trim(),
        'plans': [for (final p in _plans) p.toJson()],
      }, id: widget.tool?.id);
      ref.invalidate(businessProvider);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        avisoBiz(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) => _Shell(
    title: _category == 'servidor' ? (widget.tool == null ? 'Novo servidor' : 'Editar servidor') : (widget.tool == null ? 'Nova ferramenta' : 'Editar ferramenta'),
    saveLabel: widget.tool == null ? 'Cadastrar' : 'Salvar alterações',
    formKey: _form,
    saving: _saving,
    onSave: _salvar,
    children: [
      bizDropdown<String>(label: 'Tipo de recurso', value: _category, items: const ['ferramenta', 'servidor'], labelOf: (v) => v == 'servidor' ? 'Servidor / VPS / Hospedagem' : 'Ferramenta / Software', onChanged: (v) => setState(() => _category = v!)),
      bizField(_name, _category == 'servidor' ? 'Nome do servidor' : 'Nome da ferramenta', hint: _category == 'servidor' ? 'Ex.: VPS principal · FitFlow' : 'Ex.: Claude, OpenAI, Evolution API', validator: (v) => _obrigatorio(v, 'Informe o nome do recurso.')),
      bizField(_provider, 'Provedor / Empresa', hint: _category == 'servidor' ? 'Ex.: Hostinger, Hetzner, AWS, DigitalOcean' : 'Ex.: Anthropic, OpenAI'),
      bizDropdown<String>(
        label: 'Modelo de precificação padrão',
        value: _pricingModel,
        items: const ['mensal', 'uso', 'gratuito', 'outro'],
        labelOf: (v) => switch (v) {
          'mensal' => 'Assinatura Mensal',
          'uso' => 'Por Uso (API / Créditos)',
          'gratuito' => 'Gratuito / Open-source',
          _ => 'Outro',
        },
        onChanged: (v) => setState(() => _pricingModel = v ?? _pricingModel),
      ),
      bizField(
        _costMonthly,
        _category == 'servidor' ? r'Custo mensal do servidor (R$)' : r'Custo mensal ativo (R$)',
        hint: _category == 'servidor' ? '80.00' : '120.00',
        keyboard: const TextInputType.numberWithOptions(decimal: true),
        helper: _category == 'servidor'
            ? 'Valor mensal em reais considerado no cálculo de infraestrutura. Para planos anuais, divida o total por 12.'
            : 'Valor mensal adotado no cálculo de custos. Pode ser preenchido manualmente ou atualizado ao ativar um plano.',
      ),
      bizField(
        _notes,
        _category == 'servidor' ? 'Especificações / Finalidade' : 'Notas / Finalidade',
        hint: _category == 'servidor' ? 'Ex.: Ubuntu 24.04 · VPS principal com Docker + Nginx + PostgreSQL' : 'Ex.: Utilizado para síntese de voz e avatares nos módulos de IA',
        maxLines: 2,
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          Text(
            _category == 'servidor' ? '📦 Configurações / Planos do Servidor (${_plans.length})' : '📦 Planos da Ferramenta (${_plans.length})',
            style: alnText(14, weight: FontWeight.w800),
          ),
          const Spacer(),
          TextButton.icon(
            icon: const Icon(Icons.add_rounded, size: 16),
            label: const Text('Adicionar Plano'),
            onPressed: () => _abrirModalPlano(),
          ),
        ],
      ),
      const SizedBox(height: 6),
      if (_plans.isEmpty)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: kAlnSurface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white10),
          ),
          child: Row(
            children: [
              const Icon(Icons.info_outline_rounded, size: 16, color: kAlnTextSec),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _category == 'servidor'
                      ? 'Nenhum plano configurado. Adicione configurações (ex: VPS 4GB, Hetzner CPX21) para alternar opções de servidores facilmente.'
                      : 'Nenhum plano configurado. Adicione planos (ex: Free, Pro, Team) para alternar opções e valores de preço facilmente.',
                  style: alnText(12, color: kAlnTextSec),
                ),
              ),
            ],
          ),
        )
      else
        Column(
          children: [
            for (int i = 0; i < _plans.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: _plans[i].isActive ? const Color(0xFF38BDF8).withValues(alpha: 0.12) : kAlnSurface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _plans[i].isActive ? const Color(0xFF38BDF8).withValues(alpha: 0.5) : Colors.white10,
                    ),
                  ),
                  child: Row(
                    children: [
                      InkWell(
                        onTap: () => _ativarPlano(i),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: _plans[i].isActive ? const Color(0xFF38BDF8) : Colors.white12,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            _plans[i].isActive ? 'ATIVO' : 'ATIVAR',
                            style: alnText(10, weight: FontWeight.w800, color: _plans[i].isActive ? const Color(0xFF032830) : kAlnTextSec),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_plans[i].name, style: alnText(13, weight: FontWeight.w700)),
                            Text(
                              '${brl(_plans[i].price)} · ${_plans[i].billingCycle}',
                              style: alnText(11.5, color: const Color(0xFF34D399), weight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 16, color: kAlnTextSec),
                        tooltip: 'Editar plano',
                        onPressed: () => _abrirModalPlano(plano: _plans[i], index: i),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 16, color: Color(0xFFF87171)),
                        tooltip: 'Remover plano',
                        onPressed: () => _removerPlano(i),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      const SizedBox(height: 8),
    ],
  );
}


/// Formulário de criação e edição de Agente de IA, com funções, métricas de performance e inputs de contexto.
class BizAgentDialog extends ConsumerStatefulWidget {
  final BizAgent? agent;
  const BizAgentDialog({super.key, this.agent});

  @override
  ConsumerState<BizAgentDialog> createState() => _BizAgentDialogState();
}

class _BizAgentDialogState extends ConsumerState<BizAgentDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _roleDescription;
  late final TextEditingController _funcaoCtrl;
  late final TextEditingController _contextCtrl;
  late final TextEditingController _notes;
  late String _status;
  late List<String> _functions;
  late List<BizAgentMetric> _metrics;
  late List<String> _contextInputs;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final a = widget.agent;
    _name = TextEditingController(text: a?.name ?? '');
    _roleDescription = TextEditingController(text: a?.roleDescription ?? '');
    _funcaoCtrl = TextEditingController();
    _contextCtrl = TextEditingController();
    _notes = TextEditingController(text: a?.notes ?? '');
    _status = a?.status ?? 'ativo';
    _functions = List<String>.from(a?.functions ?? []);
    _metrics = List<BizAgentMetric>.from(a?.performanceMetrics ?? []);
    _contextInputs = List<String>.from(a?.contextInputs ?? []);
  }

  @override
  void dispose() {
    _name.dispose();
    _roleDescription.dispose();
    _funcaoCtrl.dispose();
    _contextCtrl.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _adicionarFuncao(String texto) {
    final t = texto.trim();
    if (t.isEmpty || _functions.contains(t)) return;
    setState(() {
      _functions.add(t);
      _funcaoCtrl.clear();
    });
  }

  void _adicionarMetricaRapida(String nome, {String target = '', String unit = ''}) {
    if (_metrics.any((m) => m.name.toLowerCase() == nome.toLowerCase())) return;
    setState(() {
      _metrics.add(BizAgentMetric(id: 'm_${DateTime.now().millisecondsSinceEpoch}', name: nome, target: target, unit: unit));
    });
  }

  void _adicionarContexto(String texto) {
    final t = texto.trim();
    if (t.isEmpty || _contextInputs.contains(t)) return;
    setState(() {
      _contextInputs.add(t);
      _contextCtrl.clear();
    });
  }

  Future<void> _abrirModalMetrica() async {
    final nomeCtrl = TextEditingController();
    final targetCtrl = TextEditingController();
    final unitCtrl = TextEditingController();

    final resultado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurfaceAlt,
        title: Text('📊 Adicionar Métrica de Performance', style: alnText(16, weight: FontWeight.w800)),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nomeCtrl,
                style: alnText(14),
                decoration: alnInputDecoration(label: 'Métrica', hint: 'Ex.: CTR, CPL, ROAS, Taxa de Conversão'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: targetCtrl,
                style: alnText(14),
                decoration: alnInputDecoration(label: 'Meta / Benchmark (opcional)', hint: r'Ex.: > 2.5%, < R$ 15,00, 4.0x'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: unitCtrl,
                style: alnText(14),
                decoration: alnInputDecoration(label: 'Unidade (opcional)', hint: r'Ex.: %, R$, x, dias'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF818CF8)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Adicionar'),
          ),
        ],
      ),
    );

    if (resultado == true && mounted) {
      final nome = nomeCtrl.text.trim();
      if (nome.isNotEmpty) {
        _adicionarMetricaRapida(nome, target: targetCtrl.text.trim(), unit: unitCtrl.text.trim());
      }
    }

    nomeCtrl.dispose();
    targetCtrl.dispose();
    unitCtrl.dispose();
  }

  Future<void> _salvar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(businessRepositoryProvider).salvar('agent', {
        'name': _name.text.trim(),
        'role_description': _roleDescription.text.trim(),
        'functions': _functions,
        'performance_metrics': [for (final m in _metrics) m.toJson()],
        'context_inputs': _contextInputs,
        'status': _status,
        'notes': _notes.text.trim(),
      }, id: widget.agent?.id);
      ref.invalidate(businessProvider);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        avisoBiz(context, e);
      }
    }
  }

  @override
  Widget build(BuildContext context) => _Shell(
    title: widget.agent == null ? '🤖 Novo Agente de IA' : '🤖 Editar Agente de IA',
    saveLabel: widget.agent == null ? 'Criar Agente' : 'Salvar Alterações',
    formKey: _form,
    saving: _saving,
    onSave: _salvar,
    children: [
      bizField(_name, 'Nome do Agente', hint: 'Ex.: Agente Criativo, Agente SDR, Agente Copywriter', validator: (v) => _obrigatorio(v, 'Dê um nome ao agente.')),
      bizField(_roleDescription, 'Missão / Papel Principal', hint: 'Ex.: Ideação, geração e testes A/B de criativos e copies de alta conversão', maxLines: 2),
      bizDropdown<String>(
        label: 'Status do Agente',
        value: _status,
        items: const ['ativo', 'treinamento', 'pausado', 'arquivado'],
        labelOf: (v) => switch (v) {
          'ativo' => '🟢 Ativo em Operação',
          'treinamento' => '🟡 Em Treinamento / Calibração',
          'pausado' => '⏸️ Pausado',
          _ => '📦 Arquivado',
        },
        onChanged: (v) => setState(() => _status = v ?? _status),
      ),
      const SizedBox(height: 10),
      Text('⚡ Funções do Agente (${_functions.length})', style: alnText(14, weight: FontWeight.w800)),
      const SizedBox(height: 6),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _funcaoCtrl,
              style: alnText(13.5),
              onSubmitted: _adicionarFuncao,
              decoration: alnInputDecoration(hint: 'Ex.: Gerar Copies para anuncios e LP'),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            style: IconButton.styleFrom(backgroundColor: const Color(0xFF818CF8)),
            icon: const Icon(Icons.add_rounded, size: 20),
            onPressed: () => _adicionarFuncao(_funcaoCtrl.text),
          ),
        ],
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          for (final s in const [
            'Gerar Copies para anuncios e LP',
            'Criar novos criativos',
            'Sugere novos leads magneticos',
            'Variações para testes A/B',
            'Qualificar leads no WhatsApp',
          ])
            if (!_functions.contains(s))
              ActionChip(
                label: Text('+ $s', style: alnText(11, color: const Color(0xFF818CF8))),
                backgroundColor: const Color(0xFF818CF8).withValues(alpha: 0.1),
                side: BorderSide(color: const Color(0xFF818CF8).withValues(alpha: 0.3)),
                onPressed: () => _adicionarFuncao(s),
              ),
        ],
      ),
      if (_functions.isNotEmpty) ...[
        const SizedBox(height: 8),
        for (int i = 0; i < _functions.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: kAlnSurface, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white10)),
              child: Row(
                children: [
                  const Icon(Icons.check_circle_outline_rounded, size: 15, color: Color(0xFF818CF8)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_functions[i], style: alnText(13))),
                  InkWell(
                    onTap: () => setState(() => _functions.removeAt(i)),
                    child: const Icon(Icons.close_rounded, size: 16, color: Color(0xFFF87171)),
                  ),
                ],
              ),
            ),
          ),
      ],
      const SizedBox(height: 16),
      Row(
        children: [
          Text('📊 Base de Performance (${_metrics.length})', style: alnText(14, weight: FontWeight.w800)),
          const Spacer(),
          TextButton.icon(
            icon: const Icon(Icons.add_rounded, size: 16),
            label: const Text('Métrica Custom'),
            onPressed: _abrirModalMetrica,
          ),
        ],
      ),
      const SizedBox(height: 4),
      Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          for (final (nome, meta, unidade) in const [
            ('CTR', '> 2.5%', '%'),
            ('CPL', r'< R$ 15,00', r'R$'),
            ('ROAS', '> 4.0x', 'x'),
            ('Taxa de Conversão', '> 8%', '%'),
            ('CAC', r'< R$ 40,00', r'R$'),
          ])
            if (!_metrics.any((m) => m.name.toLowerCase() == nome.toLowerCase()))
              ActionChip(
                label: Text('+ $nome', style: alnText(11, color: const Color(0xFF34D399))),
                backgroundColor: const Color(0xFF34D399).withValues(alpha: 0.1),
                side: BorderSide(color: const Color(0xFF34D399).withValues(alpha: 0.3)),
                onPressed: () => _adicionarMetricaRapida(nome, target: meta, unit: unidade),
              ),
        ],
      ),
      if (_metrics.isNotEmpty) ...[
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (int i = 0; i < _metrics.length; i++)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF34D399).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF34D399).withValues(alpha: 0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_metrics[i].name, style: alnText(12, weight: FontWeight.w700, color: const Color(0xFF34D399))),
                    if (_metrics[i].target.isNotEmpty) ...[
                      const SizedBox(width: 4),
                      Text('(${_metrics[i].target})', style: alnText(11, color: Colors.white70)),
                    ],
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () => setState(() => _metrics.removeAt(i)),
                      child: const Icon(Icons.close_rounded, size: 14, color: Color(0xFFF87171)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
      const SizedBox(height: 16),
      Text('📥 Coleta de Dados / Contexto (${_contextInputs.length})', style: alnText(14, weight: FontWeight.w800)),
      const SizedBox(height: 4),
      Text('Fontes, histórico e insumos que alimentam o raciocínio deste agente.', style: alnText(11.5, color: kAlnTextSec)),
      const SizedBox(height: 6),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _contextCtrl,
              style: alnText(13.5),
              onSubmitted: _adicionarContexto,
              decoration: alnInputDecoration(hint: 'Ex.: Histórico de campanhas Meta Ads com melhor CTR'),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            style: IconButton.styleFrom(backgroundColor: const Color(0xFF38BDF8)),
            icon: const Icon(Icons.add_rounded, size: 20),
            onPressed: () => _adicionarContexto(_contextCtrl.text),
          ),
        ],
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 6,
        runSpacing: 4,
        children: [
          for (final c in const [
            'Histórico de campanhas Meta Ads com melhor CTR',
            'Público-alvo e dores do ICP mapeado',
            'Exemplos de criativos validados pelo time',
            'Links de anúncios concorrentes de referência',
          ])
            if (!_contextInputs.contains(c))
              ActionChip(
                label: Text('+ $c', style: alnText(11, color: const Color(0xFF38BDF8))),
                backgroundColor: const Color(0xFF38BDF8).withValues(alpha: 0.1),
                side: BorderSide(color: const Color(0xFF38BDF8).withValues(alpha: 0.3)),
                onPressed: () => _adicionarContexto(c),
              ),
        ],
      ),
      if (_contextInputs.isNotEmpty) ...[
        const SizedBox(height: 8),
        for (int i = 0; i < _contextInputs.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: kAlnSurface, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white10)),
              child: Row(
                children: [
                  const Icon(Icons.input_rounded, size: 15, color: Color(0xFF38BDF8)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_contextInputs[i], style: alnText(12.5))),
                  InkWell(
                    onTap: () => setState(() => _contextInputs.removeAt(i)),
                    child: const Icon(Icons.close_rounded, size: 16, color: Color(0xFFF87171)),
                  ),
                ],
              ),
            ),
          ),
      ],
      const SizedBox(height: 12),
      bizField(_notes, 'Notas / Observações', hint: 'Diretrizes extras e lembretes para este agente', maxLines: 2),
    ],
  );
}
