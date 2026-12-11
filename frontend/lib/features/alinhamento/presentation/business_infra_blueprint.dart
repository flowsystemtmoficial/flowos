import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart' show alnInputDecoration;

// ============================================================================
// MODELOS & DRAFTS DO BLUEPRINT DA INFRAESTRUTURA
// ============================================================================

class BizTransformationFlow {
  final String input;
  final String intelligence;
  final String automation;
  final String action;
  final String output;

  const BizTransformationFlow({
    this.input = '',
    this.intelligence = '',
    this.automation = '',
    this.action = '',
    this.output = '',
  });

  factory BizTransformationFlow.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const BizTransformationFlow();
    return BizTransformationFlow(
      input: (j['input'] ?? '').toString(),
      intelligence: (j['intelligence'] ?? '').toString(),
      automation: (j['automation'] ?? '').toString(),
      action: (j['action'] ?? '').toString(),
      output: (j['output'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'input': input,
    'intelligence': intelligence,
    'automation': automation,
    'action': action,
    'output': output,
  };
}

class BizAiUseCase {
  final String aiRole;
  final String automatedAction;
  final String superiorMechanism;
  final bool valuePropositionValidated;
  final bool hasCaseOrEvidence;

  const BizAiUseCase({
    this.aiRole = '',
    this.automatedAction = '',
    this.superiorMechanism = '',
    this.valuePropositionValidated = false,
    this.hasCaseOrEvidence = false,
  });

  factory BizAiUseCase.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const BizAiUseCase();
    return BizAiUseCase(
      aiRole: (j['ai_role'] ?? j['aiRole'] ?? '').toString(),
      automatedAction: (j['automated_action'] ?? j['automatedAction'] ?? '').toString(),
      superiorMechanism: (j['superior_mechanism'] ?? j['superiorMechanism'] ?? '').toString(),
      valuePropositionValidated: j['value_proposition_validated'] == true || j['valueValidated'] == true,
      hasCaseOrEvidence: j['has_case_or_evidence'] == true || j['hasCaseEvidence'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
    'ai_role': aiRole,
    'automated_action': automatedAction,
    'superior_mechanism': superiorMechanism,
    'value_proposition_validated': valuePropositionValidated,
    'has_case_or_evidence': hasCaseOrEvidence,
  };
}

class BizTechStack {
  final bool hasCrm;
  final bool hasAiAgent;
  final bool hasAutomation;
  final bool hasDataKnowledge;
  final bool hasIntegrations;
  final bool hasReporting;
  final List<String> crm;
  final List<String> aiAgent;
  final List<String> automation;
  final List<String> dataKnowledge;
  final List<String> integrations;
  final List<String> reporting;

  const BizTechStack({
    this.hasCrm = true,
    this.hasAiAgent = true,
    this.hasAutomation = true,
    this.hasDataKnowledge = true,
    this.hasIntegrations = true,
    this.hasReporting = true,
    this.crm = const [],
    this.aiAgent = const [],
    this.automation = const [],
    this.dataKnowledge = const [],
    this.integrations = const [],
    this.reporting = const [],
  });

  static List<String> _list(dynamic v) {
    if (v is List) return v.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).toList();
    if (v is String && v.isNotEmpty) {
      return v.split(',').map((e) => e.trim()).where((s) => s.isNotEmpty).toList();
    }
    return const [];
  }

  factory BizTechStack.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const BizTechStack();
    final crmList = _list(j['crm'] ?? j['crm_system_of_record']);
    final aiList = _list(j['ai_agent'] ?? j['aiAgent']);
    final autoList = _list(j['automation']);
    final dataList = _list(j['data_knowledge'] ?? j['dataKnowledge']);
    final intList = _list(j['integrations']);
    final repList = _list(j['reporting']);

    return BizTechStack(
      hasCrm: (j['has_crm'] as bool?) ?? (crmList.isNotEmpty || j['crm'] == null),
      hasAiAgent: (j['has_ai_agent'] as bool?) ?? (aiList.isNotEmpty || j['ai_agent'] == null),
      hasAutomation: (j['has_automation'] as bool?) ?? (autoList.isNotEmpty || j['automation'] == null),
      hasDataKnowledge: (j['has_data_knowledge'] as bool?) ?? (dataList.isNotEmpty || j['data_knowledge'] == null),
      hasIntegrations: (j['has_integrations'] as bool?) ?? (intList.isNotEmpty || j['integrations'] == null),
      hasReporting: (j['has_reporting'] as bool?) ?? (repList.isNotEmpty || j['reporting'] == null),
      crm: crmList,
      aiAgent: aiList,
      automation: autoList,
      dataKnowledge: dataList,
      integrations: intList,
      reporting: repList,
    );
  }

  Map<String, dynamic> toJson() => {
    'has_crm': hasCrm,
    'has_ai_agent': hasAiAgent,
    'has_automation': hasAutomation,
    'has_data_knowledge': hasDataKnowledge,
    'has_integrations': hasIntegrations,
    'has_reporting': hasReporting,
    'crm': crm,
    'ai_agent': aiAgent,
    'automation': automation,
    'data_knowledge': dataKnowledge,
    'integrations': integrations,
    'reporting': reporting,
  };
}

// ============================================================================
// DRAFTS MUTÁVEIS PARA O FORMULÁRIO
// ============================================================================

class BizTransformationFlowDraft {
  final TextEditingController input;
  final TextEditingController intelligence;
  final TextEditingController automation;
  final TextEditingController action;
  final TextEditingController output;

  BizTransformationFlowDraft(BizTransformationFlow? initial)
      : input = TextEditingController(text: initial?.input ?? ''),
        intelligence = TextEditingController(text: initial?.intelligence ?? ''),
        automation = TextEditingController(text: initial?.automation ?? ''),
        action = TextEditingController(text: initial?.action ?? ''),
        output = TextEditingController(text: initial?.output ?? '');

  BizTransformationFlow toModel() => BizTransformationFlow(
    input: input.text.trim(),
    intelligence: intelligence.text.trim(),
    automation: automation.text.trim(),
    action: action.text.trim(),
    output: output.text.trim(),
  );

  Map<String, dynamic> toJson() => toModel().toJson();

  void dispose() {
    input.dispose();
    intelligence.dispose();
    automation.dispose();
    action.dispose();
    output.dispose();
  }
}

class BizAiUseCaseDraft {
  final TextEditingController aiRole;
  final TextEditingController automatedAction;
  final TextEditingController superiorMechanism;
  bool valuePropositionValidated;
  bool hasCaseOrEvidence;

  BizAiUseCaseDraft(BizAiUseCase? initial)
      : aiRole = TextEditingController(text: initial?.aiRole ?? ''),
        automatedAction = TextEditingController(text: initial?.automatedAction ?? ''),
        superiorMechanism = TextEditingController(text: initial?.superiorMechanism ?? ''),
        valuePropositionValidated = initial?.valuePropositionValidated ?? false,
        hasCaseOrEvidence = initial?.hasCaseOrEvidence ?? false;

  BizAiUseCase toModel() => BizAiUseCase(
    aiRole: aiRole.text.trim(),
    automatedAction: automatedAction.text.trim(),
    superiorMechanism: superiorMechanism.text.trim(),
    valuePropositionValidated: valuePropositionValidated,
    hasCaseOrEvidence: hasCaseOrEvidence,
  );

  Map<String, dynamic> toJson() => toModel().toJson();

  void dispose() {
    aiRole.dispose();
    automatedAction.dispose();
    superiorMechanism.dispose();
  }
}

class BizTechStackDraft {
  bool hasCrm;
  bool hasAiAgent;
  bool hasAutomation;
  bool hasDataKnowledge;
  bool hasIntegrations;
  bool hasReporting;
  final Set<String> crm;
  final Set<String> aiAgent;
  final Set<String> automation;
  final Set<String> dataKnowledge;
  final Set<String> integrations;
  final Set<String> reporting;

  BizTechStackDraft(BizTechStack? initial)
      : hasCrm = initial?.hasCrm ?? true,
        hasAiAgent = initial?.hasAiAgent ?? true,
        hasAutomation = initial?.hasAutomation ?? true,
        hasDataKnowledge = initial?.hasDataKnowledge ?? true,
        hasIntegrations = initial?.hasIntegrations ?? true,
        hasReporting = initial?.hasReporting ?? true,
        crm = {...?initial?.crm},
        aiAgent = {...?initial?.aiAgent},
        automation = {...?initial?.automation},
        dataKnowledge = {...?initial?.dataKnowledge},
        integrations = {...?initial?.integrations},
        reporting = {...?initial?.reporting};

  BizTechStack toModel() => BizTechStack(
    hasCrm: hasCrm,
    hasAiAgent: hasAiAgent,
    hasAutomation: hasAutomation,
    hasDataKnowledge: hasDataKnowledge,
    hasIntegrations: hasIntegrations,
    hasReporting: hasReporting,
    crm: hasCrm ? (crm.isNotEmpty ? crm.toList() : ['CRM / System of Record']) : [],
    aiAgent: hasAiAgent ? (aiAgent.isNotEmpty ? aiAgent.toList() : ['AI / Agent']) : [],
    automation: hasAutomation ? (automation.isNotEmpty ? automation.toList() : ['Automation']) : [],
    dataKnowledge: hasDataKnowledge ? (dataKnowledge.isNotEmpty ? dataKnowledge.toList() : ['Data / Knowledge']) : [],
    integrations: hasIntegrations ? (integrations.isNotEmpty ? integrations.toList() : ['Integrations']) : [],
    reporting: hasReporting ? (reporting.isNotEmpty ? reporting.toList() : ['Reporting']) : [],
  );

  Map<String, dynamic> toJson() => toModel().toJson();
}

// ============================================================================
// WIDGET DO CARD VISUAL SUPERIOR ("Sua infraestrutura em uma visão")
// ============================================================================

class InfraTransformationFlowHeaderCard extends StatelessWidget {
  final BizTransformationFlowDraft flow;

  const InfraTransformationFlowHeaderCard({
    super.key,
    required this.flow,
  });

  @override
  Widget build(BuildContext context) {
    const bgDark = Color(0xFF140D22);
    const borderPurple = Color(0xFF381F54);
    const accentPurple = Color(0xFFA78BFA);

    return AnimatedBuilder(
      animation: Listenable.merge([
        flow.input,
        flow.intelligence,
        flow.automation,
        flow.action,
        flow.output,
      ]),
      builder: (context, _) {
        final inputText = flow.input.text.trim();
        final intellText = flow.intelligence.text.trim();
        final autoText = flow.automation.text.trim();
        final actText = flow.action.text.trim();
        final outText = flow.output.text.trim();

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
          decoration: BoxDecoration(
            color: bgDark,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderPurple, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Tagline e Título
              Text(
                'FAÇA O RESULTADO APARECER NO FLUXO.',
                style: alnText(
                  10.5,
                  weight: FontWeight.w800,
                  color: accentPurple.withValues(alpha: 0.85),
                  spacing: 2.0,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Sua infraestrutura em uma visão',
                style: alnText(
                  22,
                  weight: FontWeight.w800,
                  color: Colors.white,
                  spacing: -0.4,
                ),
              ),
              const SizedBox(height: 20),

              // 5 Etapas Horizontais conectadas por setas
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildStepCard(
                      label: 'ENTRADA',
                      text: inputText.isNotEmpty
                          ? inputText
                          : 'Logo após a realização da avaliação, a clínica registra um dossiê comercial completo do...',
                      hasValue: inputText.isNotEmpty,
                      iconWidget: _buildConcentricTargetIcon(),
                    ),
                    _buildArrowDivider(),
                    _buildStepCard(
                      label: 'INTELIGÊNCIA',
                      text: intellText.isNotEmpty
                          ? intellText
                          : 'Classifica a objeção a partir da resposta do paciente (preço, medo ou dor, | tempo, "falar_...',
                      hasValue: intellText.isNotEmpty,
                      iconWidget: const Icon(
                        Icons.auto_awesome_rounded,
                        size: 14,
                        color: accentPurple,
                      ),
                    ),
                    _buildArrowDivider(),
                    _buildStepCard(
                      label: 'AUTOMAÇÃO',
                      text: autoText.isNotEmpty
                          ? autoText
                          : 'Cadência de acompanhamento (por exemplo D+1, D+3, D+7, D+15 e D+30) no WhatsApp. |...',
                      hasValue: autoText.isNotEmpty,
                      iconWidget: const Icon(
                        Icons.bolt_rounded,
                        size: 15,
                        color: accentPurple,
                      ),
                    ),
                    _buildArrowDivider(),
                    _buildStepCard(
                      label: 'AÇÃO',
                      text: actText.isNotEmpty
                          ? actText
                          : 'Mensagem personalizada no WhatsApp. Agendamento da consulta de início do |...',
                      hasValue: actText.isNotEmpty,
                      iconWidget: const Icon(
                        Icons.call_made_rounded,
                        size: 14,
                        color: accentPurple,
                      ),
                    ),
                    _buildArrowDivider(),
                    _buildStepCard(
                      label: 'RESULTADO',
                      text: outText.isNotEmpty
                          ? outText
                          : 'Mais orçamentos fechados (taxa de conversão sobe), tempo menor entre avaliação...',
                      hasValue: outText.isNotEmpty,
                      iconWidget: Transform.rotate(
                        angle: math.pi / 4,
                        child: const Icon(
                          Icons.crop_square_rounded,
                          size: 13,
                          color: accentPurple,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),
              Container(
                height: 1,
                color: borderPurple.withValues(alpha: 0.6),
              ),
              const SizedBox(height: 14),
              Text(
                'As cinco etapas abaixo refletem o desenho que você preencher.',
                style: alnText(
                  12,
                  color: const Color(0xFF94A3B8).withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static Widget _buildConcentricTargetIcon() {
    return Container(
      width: 14,
      height: 14,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFA78BFA), width: 1.3),
      ),
      child: Container(
        width: 5,
        height: 5,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0xFFA78BFA),
        ),
      ),
    );
  }

  static Widget _buildArrowDivider() {
    return Container(
      height: 140,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: const Icon(
        Icons.east_rounded,
        size: 15,
        color: Color(0xFF6B4895),
      ),
    );
  }

  static Widget _buildStepCard({
    required String label,
    required String text,
    required bool hasValue,
    required Widget iconWidget,
  }) {
    const cardBg = Color(0xFF1B142D);
    const cardBorder = Color(0xFF3F2763);
    const accentPurple = Color(0xFFA78BFA);

    return Container(
      width: 184,
      constraints: const BoxConstraints(minHeight: 140),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cardBorder, width: 1.1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: accentPurple.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: accentPurple.withValues(alpha: 0.3)),
                ),
                child: iconWidget,
              ),
              Icon(
                Icons.arrow_outward_rounded,
                size: 13,
                color: accentPurple.withValues(alpha: 0.45),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            label,
            style: alnText(
              10,
              weight: FontWeight.w800,
              color: accentPurple.withValues(alpha: 0.8),
              spacing: 0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            text,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: alnText(
              12,
              weight: hasValue ? FontWeight.w500 : FontWeight.w400,
              color: hasValue ? const Color(0xFFE2E8F0) : const Color(0xFF71717A),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// TAB UNIFICADA: AI GROWTH INFRASTRUCTURE
// (Agrupa Transformation Flow + AI Use Case + Tech Stack com o Card da Visão no topo)
// ============================================================================

class InfraAiGrowthInfrastructureTab extends StatelessWidget {
  final BizTransformationFlowDraft flow;
  final BizAiUseCaseDraft aiUseCase;
  final BizTechStackDraft techStack;

  const InfraAiGrowthInfrastructureTab({
    super.key,
    required this.flow,
    required this.aiUseCase,
    required this.techStack,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Card Visual Superior exatamente como na imagem
        InfraTransformationFlowHeaderCard(flow: flow),
        const SizedBox(height: 24),

        // 2. Seção 1: Transformation Flow (As 5 Etapas)
        _buildSectionHeader(
          badge: 'ETAPAS DO FLUXO',
          title: 'Transformation Flow',
          subtitle:
              'Mapeamento detalhado das cinco etapas: Entrada, Inteligência, Automação, Ação e Resultado.',
          icon: Icons.swap_horiz_rounded,
          accentColor: const Color(0xFFA78BFA),
        ),
        const SizedBox(height: 14),
        InfraTransformationFlowTab(flow: flow),
        const SizedBox(height: 28),

        // 3. Seção 2: AI Use Case
        _buildSectionHeader(
          badge: 'CASO DE USO DE IA',
          title: 'AI Use Case',
          subtitle:
              'Papel específico da inteligência artificial, eliminação de gargalos e validação de valor.',
          icon: Icons.psychology_outlined,
          accentColor: const Color(0xFF38BDF8),
        ),
        const SizedBox(height: 14),
        InfraAiUseCaseTab(draft: aiUseCase),
        const SizedBox(height: 28),

        // 4. Seção 3: Tech Stack (Apenas caixa de seleção como na imagem)
        InfraTechStackTab(draft: techStack),
      ],
    );
  }

  static Widget _buildSectionHeader({
    required String badge,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0F1117),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accentColor.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 18, color: accentColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        badge,
                        style: alnText(
                          9,
                          weight: FontWeight.w800,
                          color: accentColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      title,
                      style: alnText(
                        14,
                        weight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: alnText(11.5, color: kAlnTextSec),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// TAB A · TRANSFORMATION FLOW (Formulário das 5 Etapas)
// ============================================================================

class InfraTransformationFlowTab extends StatelessWidget {
  final BizTransformationFlowDraft flow;

  const InfraTransformationFlowTab({
    super.key,
    required this.flow,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildQuestionField(
          controller: flow.input,
          badge: '1 · ENTRADA',
          label: 'Input',
          question: 'O que entra no sistema?',
          hintText:
              'Ex.: Orçamento registrado após a avaliação: paciente, telefone, procedimento, valor, opções...',
          icon: Icons.radio_button_checked_rounded,
          accentColor: const Color(0xFFA78BFA),
        ),
        const SizedBox(height: 16),
        _buildQuestionField(
          controller: flow.intelligence,
          badge: '2 · INTELIGÊNCIA',
          label: 'Intelligence',
          question: 'O que a IA identifica, interpreta ou decide?',
          hintText:
              'Ex.: Classifica a objeção a partir da resposta do paciente (preço, medo, dor, tempo) e escolhe o melhor argumento.',
          icon: Icons.auto_awesome_rounded,
          accentColor: const Color(0xFFC084FC),
        ),
        const SizedBox(height: 16),
        _buildQuestionField(
          controller: flow.automation,
          badge: '3 · AUTOMAÇÃO',
          label: 'Automation',
          question: 'O que acontece sem intervenção manual?',
          hintText:
              'Ex.: Cadência de acompanhamento (por exemplo D+1, D+3, D+7, D+15 e D+30) no WhatsApp sem esquecimento.',
          icon: Icons.bolt_rounded,
          accentColor: const Color(0xFF38BDF8),
        ),
        const SizedBox(height: 16),
        _buildQuestionField(
          controller: flow.action,
          badge: '4 · AÇÃO',
          label: 'Action',
          question: 'Qual ação é executada?',
          hintText:
              'Ex.: Mensagem personalizada no WhatsApp. Agendamento da consulta de início do tratamento no sistema.',
          icon: Icons.call_made_rounded,
          accentColor: const Color(0xFF34D399),
        ),
        const SizedBox(height: 16),
        _buildQuestionField(
          controller: flow.output,
          badge: '5 · RESULTADO',
          label: 'Output',
          question: 'Qual resultado de negócio é produzido?',
          hintText:
              'Ex.: Mais orçamentos fechados (taxa de conversão sobe), tempo menor entre avaliação e procedimento.',
          icon: Icons.diamond_outlined,
          accentColor: const Color(0xFFFBBF24),
        ),
      ],
    );
  }

  static Widget _buildQuestionField({
    required TextEditingController controller,
    required String badge,
    required String label,
    required String question,
    required String hintText,
    required IconData icon,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: accentColor.withValues(alpha: 0.35)),
                ),
                child: Text(
                  badge,
                  style: alnText(10, weight: FontWeight.w800, color: accentColor),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: alnText(13.5, weight: FontWeight.w700, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            question,
            style: alnText(12, color: kAlnTextSec),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: controller,
            maxLines: 3,
            style: alnText(13),
            decoration: alnInputDecoration(
              label: '',
              hint: hintText,
            ).copyWith(
              prefixIcon: Icon(icon, size: 18, color: accentColor),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// TAB B · AI USE CASE
// ============================================================================

class InfraAiUseCaseTab extends StatefulWidget {
  final BizAiUseCaseDraft draft;

  const InfraAiUseCaseTab({
    super.key,
    required this.draft,
  });

  @override
  State<InfraAiUseCaseTab> createState() => _InfraAiUseCaseTabState();
}

class _InfraAiUseCaseTabState extends State<InfraAiUseCaseTab> {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Campo 1: Papel específico da IA e gargalo
        _buildTextAreaCard(
          controller: widget.draft.aiRole,
          badge: 'PAPEL ESPECÍFICO',
          question: 'Qual é o papel específico da IA? Qual gargalo ela elimina?',
          hintText:
              'Ex.: Interpretação de áudios e dúvidas de pacientes em tempo real, eliminando a lentidão e falta de follow-up da recepção.',
          icon: Icons.psychology_outlined,
          accentColor: const Color(0xFFA78BFA),
        ),
        const SizedBox(height: 16),

        // Campo 2: Ação manual que passa a ser automatizada
        _buildTextAreaCard(
          controller: widget.draft.automatedAction,
          badge: 'AUTOMAÇÃO DE PROCESSO',
          question: 'Qual ação antes manual passa a ser automatizada?',
          hintText:
              'Ex.: Cobrança de orçamentos parados, resposta a dúvidas sobre formas de pagamento e reagendamento de consultas canceladas.',
          icon: Icons.sync_alt_rounded,
          accentColor: const Color(0xFF38BDF8),
        ),
        const SizedBox(height: 16),

        // Campo 3: Superioridade ao processo atual
        _buildTextAreaCard(
          controller: widget.draft.superiorMechanism,
          badge: 'MECANISMO SUPERIOR',
          question: 'Por que esse mecanismo é superior ao processo atual?',
          hintText:
              'Ex.: Responde em segundos 24/7 sem cansar, mantém o tom empático e nunca esquece de fazer contato nos dias combinados.',
          icon: Icons.trending_up_rounded,
          accentColor: const Color(0xFF10B981),
        ),
        const SizedBox(height: 16),

        // Seletores binários Sim / Não
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: kAlnSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: kAlnBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Validação & Evidências no Mercado',
                style: alnText(14, weight: FontWeight.w800, color: Colors.white),
              ),
              const SizedBox(height: 4),
              Text(
                'Confirme a tração e a certeza da proposta de valor antes da escala.',
                style: alnText(12, color: kAlnTextSec),
              ),
              const SizedBox(height: 16),

              // Item 1: Proposta de valor já validada?
              _buildBinaryToggle(
                title: 'Proposta de valor já validada?',
                subtitle: 'Já foi testada e aprovada com clientes ou prospects reais?',
                value: widget.draft.valuePropositionValidated,
                onChanged: (v) => setState(() => widget.draft.valuePropositionValidated = v),
              ),
              const Divider(height: 24, color: kAlnBorder),

              // Item 2: Existe case ou evidência?
              _buildBinaryToggle(
                title: 'Existe case ou evidência?',
                subtitle: 'Há números, métricas de antes/depois ou depoimento registrado?',
                value: widget.draft.hasCaseOrEvidence,
                onChanged: (v) => setState(() => widget.draft.hasCaseOrEvidence = v),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static Widget _buildTextAreaCard({
    required TextEditingController controller,
    required String badge,
    required String question,
    required String hintText,
    required IconData icon,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: accentColor.withValues(alpha: 0.35)),
                ),
                child: Text(
                  badge,
                  style: alnText(10, weight: FontWeight.w800, color: accentColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            question,
            style: alnText(13, weight: FontWeight.w700, color: Colors.white),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: controller,
            maxLines: 3,
            style: alnText(13),
            decoration: alnInputDecoration(
              label: '',
              hint: hintText,
            ).copyWith(
              prefixIcon: Icon(icon, size: 18, color: accentColor),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _buildBinaryToggle({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: alnText(13, weight: FontWeight.w700, color: Colors.white),
              ),
              const SizedBox(height: 2),
              Text(subtitle, style: alnText(11.5, color: kAlnTextSec)),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFF0F1117),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: kAlnBorder),
          ),
          padding: const EdgeInsets.all(3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildChoiceChip(
                label: 'Não',
                selected: !value,
                activeColor: const Color(0xFFEF4444),
                onTap: () => onChanged(false),
              ),
              const SizedBox(width: 4),
              _buildChoiceChip(
                label: 'Sim',
                selected: value,
                activeColor: const Color(0xFF10B981),
                onTap: () => onChanged(true),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static Widget _buildChoiceChip({
    required String label,
    required bool selected,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? activeColor.withValues(alpha: 0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: selected ? activeColor : Colors.transparent,
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: alnText(
            12,
            weight: selected ? FontWeight.w800 : FontWeight.w500,
            color: selected ? Colors.white : kAlnTextSec,
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// TAB C · TECH STACK (Apenas caixas de seleção exatamente como na imagem)
// ============================================================================

class InfraTechStackTab extends StatefulWidget {
  final BizTechStackDraft draft;

  const InfraTechStackTab({
    super.key,
    required this.draft,
  });

  @override
  State<InfraTechStackTab> createState() => _InfraTechStackTabState();
}

class _InfraTechStackTabState extends State<InfraTechStackTab> {
  @override
  Widget build(BuildContext context) {
    const accentPurple = Color(0xFFA78BFA);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
      decoration: BoxDecoration(
        color: const Color(0xFF140D22),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF381F54), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: • C · TECH STACK (igual imagem)
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  color: accentPurple,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'C · TECH STACK',
                style: alnText(
                  11.5,
                  weight: FontWeight.w800,
                  color: accentPurple,
                  spacing: 1.8,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),

          // Duas colunas com as 6 caixas de seleção
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth > 540;

              final col1 = [
                _buildCheckboxItem(
                  label: 'CRM / System of Record',
                  checked: widget.draft.hasCrm,
                  onChanged: (v) => setState(() => widget.draft.hasCrm = v),
                ),
                const SizedBox(height: 18),
                _buildCheckboxItem(
                  label: 'Automation',
                  checked: widget.draft.hasAutomation,
                  onChanged: (v) => setState(() => widget.draft.hasAutomation = v),
                ),
                const SizedBox(height: 18),
                _buildCheckboxItem(
                  label: 'Integrations',
                  checked: widget.draft.hasIntegrations,
                  onChanged: (v) => setState(() => widget.draft.hasIntegrations = v),
                ),
              ];

              final col2 = [
                _buildCheckboxItem(
                  label: 'AI / Agent',
                  checked: widget.draft.hasAiAgent,
                  onChanged: (v) => setState(() => widget.draft.hasAiAgent = v),
                ),
                const SizedBox(height: 18),
                _buildCheckboxItem(
                  label: 'Data / Knowledge',
                  checked: widget.draft.hasDataKnowledge,
                  onChanged: (v) => setState(() => widget.draft.hasDataKnowledge = v),
                ),
                const SizedBox(height: 18),
                _buildCheckboxItem(
                  label: 'Reporting',
                  checked: widget.draft.hasReporting,
                  onChanged: (v) => setState(() => widget.draft.hasReporting = v),
                ),
              ];

              if (isWide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: col1,
                      ),
                    ),
                    const SizedBox(width: 32),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: col2,
                      ),
                    ),
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...col1,
                  const SizedBox(height: 18),
                  ...col2,
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCheckboxItem({
    required String label,
    required bool checked,
    required ValueChanged<bool> onChanged,
  }) {
    const accentPurple = Color(0xFFA78BFA);

    return InkWell(
      onTap: () => onChanged(!checked),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: checked ? accentPurple : const Color(0xFF1B142D),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: checked ? accentPurple : const Color(0xFF4C2A75),
                  width: 1.5,
                ),
                boxShadow: checked
                    ? [
                        BoxShadow(
                          color: accentPurple.withValues(alpha: 0.35),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: checked
                  ? const Icon(
                      Icons.check_rounded,
                      size: 15,
                      color: Colors.white,
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                label,
                style: alnText(
                  14,
                  weight: FontWeight.w700,
                  color: checked ? Colors.white : const Color(0xFF94A3B8),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// MODELOS & DRAFTS DAS NOVAS ABAS DE CORE ASSETS, VARIÁVEIS, DEPLOY E TESTE
// ============================================================================

class BizCoreAssets {
  final List<String> selectedAssets;
  final Map<String, String> notes;
  final List<String> customAssets;

  const BizCoreAssets({
    this.selectedAssets = const [],
    this.notes = const {},
    this.customAssets = const [],
  });

  factory BizCoreAssets.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const BizCoreAssets();
    final list = (j['selected_assets'] as List? ?? const [])
        .map((e) => e.toString().trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final custom = (j['custom_assets'] as List? ?? const [])
        .map((e) => e.toString().trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final rawNotes = j['notes'] is Map ? Map<String, dynamic>.from(j['notes'] as Map) : const <String, dynamic>{};
    return BizCoreAssets(
      selectedAssets: list,
      notes: {for (final e in rawNotes.entries) e.key: e.value.toString()},
      customAssets: custom,
    );
  }

  Map<String, dynamic> toJson() => {
    'selected_assets': selectedAssets,
    'notes': notes,
    'custom_assets': customAssets,
  };
}

class BizCoreAssetsDraft {
  static const defaultPresets = [
    'Estrutura do CRM',
    'Workflows',
    'Automações',
    'Prompt Master',
    'AI Agent',
    'Knowledge Base',
    'Templates',
    'Integrações-base',
    'Dashboard / Reporting',
    'SOPs / Checklists',
  ];

  final Set<String> selectedAssets;
  final Map<String, TextEditingController> notes;
  final List<String> customAssets;

  BizCoreAssetsDraft(BizCoreAssets? initial)
      : selectedAssets = {...?initial?.selectedAssets},
        notes = {
          for (final opt in defaultPresets)
            opt: TextEditingController(text: initial?.notes[opt] ?? ''),
          for (final c in (initial?.customAssets ?? []))
            c: TextEditingController(text: initial?.notes[c] ?? ''),
        },
        customAssets = [...?initial?.customAssets];

  void addCustom(String name) {
    if (name.isNotEmpty && !customAssets.contains(name) && !defaultPresets.contains(name)) {
      customAssets.add(name);
      selectedAssets.add(name);
      notes[name] = TextEditingController();
    }
  }

  BizCoreAssets toModel() => BizCoreAssets(
    selectedAssets: selectedAssets.toList(),
    notes: {
      for (final e in notes.entries)
        if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim(),
    },
    customAssets: customAssets,
  );

  Map<String, dynamic> toJson() => toModel().toJson();

  void dispose() {
    for (final c in notes.values) {
      c.dispose();
    }
  }
}

class BizClientVariableItem {
  final String id;
  final String name;
  final String description;

  const BizClientVariableItem({
    required this.id,
    this.name = '',
    this.description = '',
  });

  factory BizClientVariableItem.fromJson(Map<String, dynamic> j) => BizClientVariableItem(
    id: (j['id'] ?? '').toString(),
    name: (j['name'] ?? '').toString(),
    description: (j['description'] ?? '').toString(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
  };
}

class BizClientVariableItemDraft {
  final String id;
  final TextEditingController name;
  final TextEditingController description;

  BizClientVariableItemDraft({
    String? id,
    String? name,
    String? description,
  })  : id = id ?? 'var_${DateTime.now().millisecondsSinceEpoch}_${(1000 + (DateTime.now().microsecond % 9000))}',
        name = TextEditingController(text: name ?? ''),
        description = TextEditingController(text: description ?? '');

  void dispose() {
    name.dispose();
    description.dispose();
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name.text.trim(),
    'description': description.text.trim(),
  };
}

class BizClientVariablesDraft {
  final List<BizClientVariableItemDraft> items;

  BizClientVariablesDraft(List<dynamic>? initial)
      : items = [
          for (final raw in (initial ?? const []))
            if (raw is Map)
              BizClientVariableItemDraft(
                id: raw['id']?.toString(),
                name: raw['name']?.toString(),
                description: raw['description']?.toString(),
              )
            else if (raw is String && raw.isNotEmpty)
              BizClientVariableItemDraft(name: raw),
        ];

  void addEmpty() {
    items.add(BizClientVariableItemDraft());
  }

  void removeAt(int index) {
    if (index >= 0 && index < items.length) {
      final removed = items.removeAt(index);
      removed.dispose();
    }
  }

  List<Map<String, dynamic>> toJson() => [
    for (final it in items)
      if (it.name.text.trim().isNotEmpty || it.description.text.trim().isNotEmpty)
        it.toJson(),
  ];

  void dispose() {
    for (final it in items) {
      it.dispose();
    }
  }
}

class BizDeploymentLogic {
  static const defaultSteps = [
    'Duplicar a estrutura-base',
    'Inserir dados e contexto do cliente',
    'Conectar contas e fontes de dados',
    'Configurar variáveis específicas',
    'Validar o funcionamento',
    'Liberar a infraestrutura',
  ];

  final Map<int, bool> stepCompleted;
  final Map<int, String> stepNotes;

  const BizDeploymentLogic({
    this.stepCompleted = const {},
    this.stepNotes = const {},
  });

  factory BizDeploymentLogic.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const BizDeploymentLogic();
    final completed = <int, bool>{};
    final notes = <int, String>{};
    if (j['completed'] is Map) {
      final m = j['completed'] as Map;
      for (final e in m.entries) {
        final idx = int.tryParse(e.key.toString());
        if (idx != null) completed[idx] = e.value == true;
      }
    }
    if (j['notes'] is Map) {
      final m = j['notes'] as Map;
      for (final e in m.entries) {
        final idx = int.tryParse(e.key.toString());
        if (idx != null) notes[idx] = e.value.toString();
      }
    }
    return BizDeploymentLogic(stepCompleted: completed, stepNotes: notes);
  }

  Map<String, dynamic> toJson() => {
    'completed': {for (final e in stepCompleted.entries) e.key.toString(): e.value},
    'notes': {for (final e in stepNotes.entries) e.key.toString(): e.value},
  };
}

class BizDeploymentLogicDraft {
  final Map<int, bool> stepCompleted;
  final Map<int, TextEditingController> stepNotes;

  BizDeploymentLogicDraft(BizDeploymentLogic? initial)
      : stepCompleted = {
          for (int i = 0; i < BizDeploymentLogic.defaultSteps.length; i++)
            i: initial?.stepCompleted[i] ?? false,
        },
        stepNotes = {
          for (int i = 0; i < BizDeploymentLogic.defaultSteps.length; i++)
            i: TextEditingController(text: initial?.stepNotes[i] ?? ''),
        };

  BizDeploymentLogic toModel() => BizDeploymentLogic(
    stepCompleted: stepCompleted,
    stepNotes: {
      for (final e in stepNotes.entries)
        if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim(),
    },
  );

  Map<String, dynamic> toJson() => toModel().toJson();

  void dispose() {
    for (final c in stepNotes.values) {
      c.dispose();
    }
  }
}

class BizProductizationTest {
  final String standardizationPct;
  final String bottlenecks;

  const BizProductizationTest({
    this.standardizationPct = '80%',
    this.bottlenecks = '',
  });

  factory BizProductizationTest.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const BizProductizationTest();
    return BizProductizationTest(
      standardizationPct: (j['standardization_pct'] ?? j['standardizationPct'] ?? '80%').toString(),
      bottlenecks: (j['bottlenecks'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'standardization_pct': standardizationPct,
    'bottlenecks': bottlenecks,
  };
}

class BizProductizationTestDraft {
  String standardizationPct;
  final TextEditingController bottlenecks;

  BizProductizationTestDraft(BizProductizationTest? initial)
      : standardizationPct = initial?.standardizationPct ?? '80%',
        bottlenecks = TextEditingController(text: initial?.bottlenecks ?? '');

  BizProductizationTest toModel() => BizProductizationTest(
    standardizationPct: standardizationPct,
    bottlenecks: bottlenecks.text.trim(),
  );

  Map<String, dynamic> toJson() => toModel().toJson();

  void dispose() {
    bottlenecks.dispose();
  }
}

// ============================================================================
// TAB UNIFICADA: PRODUTIZAÇÃO
// (Agrupa Core Assets + Client Variables + Deployment Logic + Productization Test)
// ============================================================================

// ============================================================================
// TAB UNIFICADA: PRODUTIZAÇÃO
// (Agrupa Core Assets + Client Variables + Deployment Logic + Productization Test)
// ============================================================================

class InfraProductizationTab extends StatelessWidget {
  final BizCoreAssetsDraft coreAssets;
  final BizClientVariablesDraft clientVariables;
  final BizDeploymentLogicDraft deploymentLogic;
  final BizProductizationTestDraft productizationTest;
  final VoidCallback? onCopyPrompt;

  const InfraProductizationTab({
    super.key,
    required this.coreAssets,
    required this.clientVariables,
    required this.deploymentLogic,
    required this.productizationTest,
    this.onCopyPrompt,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Card Visual Superior: "Um sistema, diferentes clientes" (igual imagem)
        InfraProductizationHeaderCard(
          coreAssets: coreAssets,
          clientVariables: clientVariables,
        ),
        const SizedBox(height: 24),

        // 1. Core Assets — o que será construído uma única vez?
        InfraCoreAssetsTab(draft: coreAssets),
        const SizedBox(height: 24),

        // 2. Client Variables — o que muda de cliente para cliente?
        InfraClientVariablesTab(
          draft: clientVariables,
          onCopyPrompt: onCopyPrompt,
        ),
        const SizedBox(height: 24),

        // 3. Deployment Logic — passos fixos de implantação
        InfraDeploymentLogicTab(draft: deploymentLogic),
        const SizedBox(height: 24),

        // 4. Productization Test — replicabilidade e padronização
        InfraProductizationTestTab(draft: productizationTest),
      ],
    );
  }
}

// ============================================================================
// WIDGET DO CARD SUPERIOR DE PRODUTIZAÇÃO ("Um sistema, diferentes clientes")
// ============================================================================

class InfraProductizationHeaderCard extends StatelessWidget {
  final BizCoreAssetsDraft coreAssets;
  final BizClientVariablesDraft clientVariables;

  const InfraProductizationHeaderCard({
    super.key,
    required this.coreAssets,
    required this.clientVariables,
  });

  @override
  Widget build(BuildContext context) {
    const bgDark = Color(0xFF140D22);
    const borderPurple = Color(0xFF381F54);
    const accentPurple = Color(0xFFA78BFA);

    // Lista de componentes escolhidos
    final chosenAssets = coreAssets.selectedAssets.isNotEmpty
        ? coreAssets.selectedAssets.toList()
        : [
            'Estrutura do CRM',
            'Workflows',
            'Automações',
            'Prompt Master',
            'AI Agent',
            'Knowledge Base',
            'Templates',
            'Integrações-base',
            'Dashboard / Reporting',
            'SOPs / Checklists',
          ];
    final count = chosenAssets.length;
    final assetsText = chosenAssets.join(' · ');

    // Lista de variáveis (usando as do usuário ou fallback idêntico à imagem)
    final userVars = clientVariables.items
        .map((e) => e.name.text.trim())
        .where((t) => t.isNotEmpty)
        .toList();

    final defaultVars = [
      'Identidade e tom da clínica',
      'Catálogo comercial',
      'Fonte dos orçamentos',
      'Regras de passagem para humano e agenda',
    ];

    final displayVars = userVars.isNotEmpty ? userVars : defaultVars;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
      decoration: BoxDecoration(
        color: bgDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderPurple, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Tagline e Título
          Text(
            'CONSTRUA A BASE. ADAPTE O CONTEXTO.',
            style: alnText(
              10.5,
              weight: FontWeight.w800,
              color: accentPurple.withValues(alpha: 0.85),
              spacing: 2.0,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Um sistema, diferentes clientes',
            style: alnText(
              22,
              weight: FontWeight.w800,
              color: Colors.white,
              spacing: -0.4,
            ),
          ),
          const SizedBox(height: 24),

          // Bloco Superior: Ícone 3D em perspectiva isométrica + Textos
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildIsometricStackIcon(),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ESTRUTURA REUTILIZÁVEL',
                      style: alnText(
                        9.5,
                        weight: FontWeight.w800,
                        color: accentPurple.withValues(alpha: 0.9),
                        spacing: 1.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$count componentes escolhidos',
                      style: alnText(
                        18,
                        weight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      assetsText,
                      style: alnText(
                        12,
                        weight: FontWeight.w500,
                        color: const Color(0xFFCBD5E1).withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),

          // Divisor sutil
          Container(
            height: 1,
            color: borderPurple.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 20),

          // Bloco Inferior: 4 Cards de Variáveis (com scroll horizontal responsivo)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                for (int i = 0; i < displayVars.length; i++) ...[
                  _buildVariableCard(
                    index: i + 1,
                    title: displayVars[i],
                  ),
                  if (i < displayVars.length - 1) const SizedBox(width: 14),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Rodapé
          Text(
            'Defina o que se repete e o que precisa mudar em cada implantação.',
            style: alnText(
              12,
              color: const Color(0xFF94A3B8).withValues(alpha: 0.8),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _buildIsometricStackIcon() {
    return SizedBox(
      width: 68,
      height: 68,
      child: CustomPaint(
        painter: _IsometricLayersPainter(),
      ),
    );
  }

  static Widget _buildVariableCard({
    required int index,
    required String title,
  }) {
    const cardBg = Color(0xFF1B142D);
    const cardBorder = Color(0xFF3F2763);
    const accentPurple = Color(0xFFA78BFA);

    final idxStr = index < 10 ? '0$index' : '$index';

    return Container(
      width: 190,
      constraints: const BoxConstraints(minHeight: 88),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cardBorder, width: 1.1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'VARIÁVEL $idxStr',
            style: alnText(
              9,
              weight: FontWeight.w800,
              color: accentPurple.withValues(alpha: 0.8),
              spacing: 0.8,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: alnText(
              12.5,
              weight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _IsometricLayersPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    const layerCount = 4;
    final colors = [
      const Color(0xFF4C1D95),
      const Color(0xFF6D28D9),
      const Color(0xFF8B5CF6),
      const Color(0xFFA78BFA),
    ];

    for (int i = 0; i < layerCount; i++) {
      final yOffset = h * 0.68 - (i * (h * 0.16));
      final path = Path();
      path.moveTo(w * 0.5, yOffset - h * 0.18);
      path.lineTo(w * 0.94, yOffset);
      path.lineTo(w * 0.5, yOffset + h * 0.18);
      path.lineTo(w * 0.06, yOffset);
      path.close();

      final paint = Paint()
        ..color = colors[i]
        ..style = PaintingStyle.fill;

      if (i > 0) {
        canvas.drawShadow(path, Colors.black.withValues(alpha: 0.4), 3, false);
      }

      canvas.drawPath(path, paint);

      final strokePaint = Paint()
        ..color = Colors.white.withValues(alpha: i == layerCount - 1 ? 0.4 : 0.2)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      canvas.drawPath(path, strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ============================================================================
// SEÇÃO: CORE ASSETS
// ============================================================================

class InfraCoreAssetsTab extends StatefulWidget {
  final BizCoreAssetsDraft draft;

  const InfraCoreAssetsTab({
    super.key,
    required this.draft,
  });

  @override
  State<InfraCoreAssetsTab> createState() => _InfraCoreAssetsTabState();
}

class _InfraCoreAssetsTabState extends State<InfraCoreAssetsTab> {
  void _addCustomAsset() async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Adicionar Core Asset', style: alnText(15, weight: FontWeight.w700)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: alnText(13),
          decoration: const InputDecoration(
            labelText: 'Nome do asset',
            hintText: 'Ex.: Base de Roteiros de Vídeo, Webhook Hub...',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Adicionar'),
          ),
        ],
      ),
    );

    if (name != null && name.isNotEmpty) {
      setState(() => widget.draft.addCustom(name));
    }
  }

  @override
  Widget build(BuildContext context) {
    const accentColor = Color(0xFFA78BFA);
    final allAssets = [
      ...BizCoreAssetsDraft.defaultPresets,
      ...widget.draft.customAssets,
    ];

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
                  border: Border.all(color: accentColor.withValues(alpha: 0.35)),
                ),
                child: const Icon(Icons.foundation_rounded, size: 17, color: accentColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Core Assets',
                      style: alnText(15, weight: FontWeight.w800, color: Colors.white),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '— o que será construído uma única vez?',
                      style: alnText(12, color: accentColor.withValues(alpha: 0.9), weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: _addCustomAsset,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: accentColor,
                ),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('Outro'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: kAlnBorder),
          const SizedBox(height: 16),

          Text(
            'Selecione os ativos que você constrói de forma definitiva e reaproveita em todos os clientes desta infraestrutura.',
            style: alnText(12, color: kAlnTextSec),
          ),
          const SizedBox(height: 16),

          for (final asset in allAssets) ...[
            _buildAssetCard(asset, accentColor),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _buildAssetCard(String asset, Color accentColor) {
    final isSelected = widget.draft.selectedAssets.contains(asset);
    final noteCtrl = widget.draft.notes[asset] ??= TextEditingController();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isSelected ? accentColor.withValues(alpha: 0.08) : const Color(0xFF11141C),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isSelected ? accentColor.withValues(alpha: 0.45) : const Color(0xFF222634),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: Checkbox(
                  value: isSelected,
                  activeColor: accentColor,
                  checkColor: const Color(0xFF090D16),
                  side: BorderSide(
                    color: isSelected ? accentColor : const Color(0xFF4B5563),
                    width: 1.5,
                  ),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                  onChanged: (v) {
                    setState(() {
                      if (v == true) {
                        widget.draft.selectedAssets.add(asset);
                      } else {
                        widget.draft.selectedAssets.remove(asset);
                      }
                    });
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  asset,
                  style: alnText(
                    13.5,
                    weight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? Colors.white : const Color(0xFFCBD5E1),
                  ),
                ),
              ),
              if (isSelected)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'CORE ASSET',
                    style: alnText(9.5, weight: FontWeight.w800, color: accentColor),
                  ),
                ),
            ],
          ),
          if (isSelected) ...[
            const SizedBox(height: 10),
            TextFormField(
              controller: noteCtrl,
              style: alnText(12),
              decoration: alnInputDecoration(
                label: 'Instrução / Link ou Detalhes do $asset',
                hint: 'Ex.: Estrutura de tags no Kommo, repositório de prompts no GitHub...',
              ).copyWith(isDense: true),
            ),
          ],
        ],
      ),
    );
  }
}

// ============================================================================
// TAB E · CLIENT VARIABLES
// ============================================================================

class InfraClientVariablesTab extends StatefulWidget {
  final BizClientVariablesDraft draft;
  final VoidCallback? onCopyPrompt;

  const InfraClientVariablesTab({
    super.key,
    required this.draft,
    this.onCopyPrompt,
  });

  @override
  State<InfraClientVariablesTab> createState() => _InfraClientVariablesTabState();
}

class _InfraClientVariablesTabState extends State<InfraClientVariablesTab> {
  @override
  Widget build(BuildContext context) {
    const accentColor = Color(0xFF38BDF8);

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
                  border: Border.all(color: accentColor.withValues(alpha: 0.35)),
                ),
                child: const Icon(Icons.tune_rounded, size: 17, color: accentColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Client Variables',
                      style: alnText(15, weight: FontWeight.w800, color: Colors.white),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '— o que muda de cliente para cliente?',
                      style: alnText(12, color: accentColor, weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              if (widget.onCopyPrompt != null) ...[
                OutlinedButton.icon(
                  onPressed: widget.onCopyPrompt,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: accentColor,
                    side: BorderSide(color: accentColor.withValues(alpha: 0.5)),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 14),
                  label: const Text('Copiar perguntas para IA'),
                ),
                const SizedBox(width: 8),
              ],
              FilledButton.icon(
                onPressed: () => setState(() => widget.draft.addEmpty()),
                style: FilledButton.styleFrom(
                  backgroundColor: accentColor,
                  foregroundColor: const Color(0xFF090D16),
                  visualDensity: VisualDensity.compact,
                ),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('Adicionar variável'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: kAlnBorder),
          const SizedBox(height: 16),

          Text(
            'Mapeie os parâmetros individuais que precisam ser preenchidos ou customizados em cada nova implantação (ex.: Tom de voz, Catálogo de produtos, Chaves de API, Horário de funcionamento).',
            style: alnText(12, color: kAlnTextSec),
          ),
          const SizedBox(height: 16),

          if (widget.draft.items.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
              decoration: BoxDecoration(
                color: const Color(0xFF0F1117),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF222634), style: BorderStyle.solid),
              ),
              child: Column(
                children: [
                  const Icon(Icons.playlist_add_rounded, size: 36, color: Color(0xFF475569)),
                  const SizedBox(height: 10),
                  Text(
                    'Nenhuma variável de cliente adicionada ainda.',
                    style: alnText(13, weight: FontWeight.w600, color: const Color(0xFF94A3B8)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Clique no botão abaixo para adicionar os campos que mudam por cliente.',
                    style: alnText(11.5, color: kAlnTextSec),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: [
                      if (widget.onCopyPrompt != null)
                        FilledButton.icon(
                          onPressed: widget.onCopyPrompt,
                          style: FilledButton.styleFrom(
                            backgroundColor: accentColor.withValues(alpha: 0.18),
                            foregroundColor: accentColor,
                          ),
                          icon: const Icon(Icons.copy_rounded, size: 16),
                          label: const Text('Copiar perguntas para IA'),
                        ),
                      OutlinedButton.icon(
                        onPressed: () => setState(() => widget.draft.addEmpty()),
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text('Adicionar primeira variável'),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else
            for (int i = 0; i < widget.draft.items.length; i++) ...[
              _buildVariableItemCard(i, widget.draft.items[i], accentColor),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }

  Widget _buildVariableItemCard(int index, BizClientVariableItemDraft item, Color accentColor) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF11141C),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF222634)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  'VAR #${index + 1}',
                  style: alnText(9.5, weight: FontWeight.w800, color: accentColor),
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Remover variável',
                icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFEF4444)),
                onPressed: () => setState(() => widget.draft.removeAt(index)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: item.name,
            style: alnText(13, weight: FontWeight.w700),
            decoration: alnInputDecoration(
              label: 'Nome da variável / Parâmetro',
              hint: 'Ex.: Tom de voz e Persona, Catálogo de preços e convênios, Chave do WhatsApp...',
            ).copyWith(isDense: true),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: item.description,
            maxLines: 2,
            style: alnText(12),
            decoration: alnInputDecoration(
              label: 'Descrição / O que precisa ser coletado e onde entra no sistema',
              hint: 'Ex.: Coletado no formulário de onboarding e injetado no prompt de sistema do agente.',
            ).copyWith(isDense: true),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// TAB F · DEPLOYMENT LOGIC (Conjunto de passos fixo)
// ============================================================================

class InfraDeploymentLogicTab extends StatefulWidget {
  final BizDeploymentLogicDraft draft;

  const InfraDeploymentLogicTab({
    super.key,
    required this.draft,
  });

  @override
  State<InfraDeploymentLogicTab> createState() => _InfraDeploymentLogicTabState();
}

class _InfraDeploymentLogicTabState extends State<InfraDeploymentLogicTab> {
  @override
  Widget build(BuildContext context) {
    const accentColor = Color(0xFF10B981);
    final steps = BizDeploymentLogic.defaultSteps;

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
                  border: Border.all(color: accentColor.withValues(alpha: 0.35)),
                ),
                child: const Icon(Icons.rocket_launch_rounded, size: 17, color: accentColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Deployment Logic',
                      style: alnText(15, weight: FontWeight.w800, color: Colors.white),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '— conjunto de passos fixo para implantação de cada cliente',
                      style: alnText(12, color: accentColor, weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: kAlnBorder),
          const SizedBox(height: 16),

          Text(
            'Esteira padronizada para replicar esta infraestrutura com velocidade e segurança a cada novo contrato.',
            style: alnText(12, color: kAlnTextSec),
          ),
          const SizedBox(height: 16),

          for (int i = 0; i < steps.length; i++) ...[
            _buildStepRow(i, steps[i], accentColor),
            if (i < steps.length - 1)
              Padding(
                padding: const EdgeInsets.only(left: 20, top: 2, bottom: 2),
                child: Container(
                  width: 2,
                  height: 16,
                  color: const Color(0xFF222634),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildStepRow(int index, String title, Color accentColor) {
    final isDone = widget.draft.stepCompleted[index] ?? false;
    final noteCtrl = widget.draft.stepNotes[index] ??= TextEditingController();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDone ? accentColor.withValues(alpha: 0.08) : const Color(0xFF11141C),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDone ? accentColor.withValues(alpha: 0.45) : const Color(0xFF222634),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isDone ? accentColor : const Color(0xFF1E2433),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '${index + 1}',
                  style: alnText(
                    11,
                    weight: FontWeight.w800,
                    color: isDone ? const Color(0xFF090D16) : Colors.white70,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: alnText(
                    13.5,
                    weight: FontWeight.w700,
                    color: isDone ? Colors.white : const Color(0xFFE2E8F0),
                  ),
                ),
              ),
              SizedBox(
                width: 20,
                height: 20,
                child: Checkbox(
                  value: isDone,
                  activeColor: accentColor,
                  checkColor: const Color(0xFF090D16),
                  side: BorderSide(
                    color: isDone ? accentColor : const Color(0xFF4B5563),
                    width: 1.5,
                  ),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                  onChanged: (v) {
                    setState(() => widget.draft.stepCompleted[index] = v ?? false);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: noteCtrl,
            style: alnText(12),
            decoration: alnInputDecoration(
              label: 'Checklist / Detalhes de $title',
              hint: 'Ex.: Procedimentos, links de templates, checklist de validação...',
            ).copyWith(isDense: true),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// TAB G · PRODUCTIZATION TEST
// ============================================================================

class InfraProductizationTestTab extends StatefulWidget {
  final BizProductizationTestDraft draft;

  const InfraProductizationTestTab({
    super.key,
    required this.draft,
  });

  @override
  State<InfraProductizationTestTab> createState() => _InfraProductizationTestTabState();
}

class _InfraProductizationTestTabState extends State<InfraProductizationTestTab> {
  static const percentages = ['20%', '40%', '60%', '80%', '90%+'];

  Color _pctColor(String pct) {
    switch (pct) {
      case '20%':
        return const Color(0xFFEF4444);
      case '40%':
        return const Color(0xFFF97316);
      case '60%':
        return const Color(0xFFFBBF24);
      case '80%':
        return const Color(0xFF10B981);
      case '90%+':
        return const Color(0xFF06B6D4);
      default:
        return const Color(0xFFA78BFA);
    }
  }

  @override
  Widget build(BuildContext context) {
    const accentColor = Color(0xFFF59E0B);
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
                  border: Border.all(color: accentColor.withValues(alpha: 0.35)),
                ),
                child: const Icon(Icons.analytics_rounded, size: 17, color: accentColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Productization Test',
                      style: alnText(15, weight: FontWeight.w800, color: Colors.white),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '— quanto dessa infraestrutura pode ser padronizada e replicada em escala?',
                      style: alnText(12, color: accentColor, weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: kAlnBorder),
          const SizedBox(height: 20),

          // Seletor de Porcentagem
          Text(
            'quanto pode ser padronizado?',
            style: alnText(13.5, weight: FontWeight.w700, color: Colors.white),
          ),
          const SizedBox(height: 4),
          Text(
            'Grau de replicação direta sem necessidade de retrabalho ou desenvolvimento customizado.',
            style: alnText(12, color: kAlnTextSec),
          ),
          const SizedBox(height: 14),

          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final pct in percentages)
                _buildPercentageChip(pct, widget.draft.standardizationPct == pct),
            ],
          ),

          const SizedBox(height: 24),
          const Divider(height: 1, color: kAlnBorder),
          const SizedBox(height: 20),

          // Campo 2: O que ainda impede essa infraestrutura de ser altamente replicável?
          Text(
            'O que ainda impede essa infraestrutura de ser altamente replicável?',
            style: alnText(13.5, weight: FontWeight.w700, color: Colors.white),
          ),
          const SizedBox(height: 4),
          Text(
            'Descreva os gargalos manuais, integrações frágeis ou dependências técnicas que ainda exigem intervenção humana.',
            style: alnText(12, color: kAlnTextSec),
          ),
          const SizedBox(height: 12),

          TextFormField(
            controller: widget.draft.bottlenecks,
            maxLines: 4,
            style: alnText(13),
            decoration: alnInputDecoration(
              label: '',
              hint:
                  'Ex.: Falta de conectores nativos para sistemas ERP legados de clínicas; necessidade de gravar áudios personalizados para cada médico; aprovação manual de templates no WhatsApp Cloud API...',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPercentageChip(String pct, bool isSelected) {
    final chipColor = _pctColor(pct);

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => setState(() => widget.draft.standardizationPct = pct),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? chipColor.withValues(alpha: 0.2) : const Color(0xFF11141C),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? chipColor : const Color(0xFF222634),
            width: isSelected ? 1.8 : 1,
          ),
        ),
        child: Column(
          children: [
            Text(
              pct,
              style: alnText(
                16,
                weight: FontWeight.w900,
                color: isSelected ? Colors.white : const Color(0xFF94A3B8),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              isSelected ? 'SELECIONADO' : 'PADRÃO',
              style: alnText(
                9,
                weight: FontWeight.w800,
                color: isSelected ? chipColor : const Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// MODELOS & DRAFTS DO MECANISMO ÚNICO
// ============================================================================

class BizUniqueMechanism {
  static const defaultSuffixes = [
    'SYSTEM',
    'ENGINE',
    'PROTOCOL',
    'OS',
    'METHOD',
    'FRAMEWORK',
  ];

  final List<String> nameOptions;
  final String chosenName;
  final String chosenSuffix;
  final String whyDifferentNewApproach;
  final String whyDifferentHardToCompare;
  final String whyDifferentNotJustAutomation;
  final String oneLinerMechanism;
  final String oneLinerWhat;
  final String oneLinerInput;
  final String oneLinerOutput;
  final String oneLinerOldWay;

  const BizUniqueMechanism({
    this.nameOptions = const ['', '', '', '', ''],
    this.chosenName = '',
    this.chosenSuffix = 'OS',
    this.whyDifferentNewApproach = '',
    this.whyDifferentHardToCompare = '',
    this.whyDifferentNotJustAutomation = '',
    this.oneLinerMechanism = '',
    this.oneLinerWhat = '',
    this.oneLinerInput = '',
    this.oneLinerOutput = '',
    this.oneLinerOldWay = '',
  });

  factory BizUniqueMechanism.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const BizUniqueMechanism();
    final rawOptions = (j['name_options'] as List? ?? const [])
        .map((e) => e.toString())
        .toList();
    final options = List<String>.generate(
      5,
      (i) => i < rawOptions.length ? rawOptions[i] : '',
    );
    return BizUniqueMechanism(
      nameOptions: options,
      chosenName: (j['chosen_name'] ?? '').toString(),
      chosenSuffix: (j['chosen_suffix'] ?? 'OS').toString(),
      whyDifferentNewApproach: (j['why_different_new_approach'] ?? '').toString(),
      whyDifferentHardToCompare: (j['why_different_hard_to_compare'] ?? '').toString(),
      whyDifferentNotJustAutomation: (j['why_different_not_just_automation'] ?? '').toString(),
      oneLinerMechanism: (j['one_liner_mechanism'] ?? '').toString(),
      oneLinerWhat: (j['one_liner_what'] ?? '').toString(),
      oneLinerInput: (j['one_liner_input'] ?? '').toString(),
      oneLinerOutput: (j['one_liner_output'] ?? '').toString(),
      oneLinerOldWay: (j['one_liner_old_way'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'name_options': nameOptions,
    'chosen_name': chosenName,
    'chosen_suffix': chosenSuffix,
    'why_different_new_approach': whyDifferentNewApproach,
    'why_different_hard_to_compare': whyDifferentHardToCompare,
    'why_different_not_just_automation': whyDifferentNotJustAutomation,
    'one_liner_mechanism': oneLinerMechanism,
    'one_liner_what': oneLinerWhat,
    'one_liner_input': oneLinerInput,
    'one_liner_output': oneLinerOutput,
    'one_liner_old_way': oneLinerOldWay,
  };
}

class BizUniqueMechanismDraft {
  final List<TextEditingController> nameOptions;
  final TextEditingController chosenName;
  String chosenSuffix;
  final TextEditingController whyDifferentNewApproach;
  final TextEditingController whyDifferentHardToCompare;
  final TextEditingController whyDifferentNotJustAutomation;
  final TextEditingController oneLinerMechanism;
  final TextEditingController oneLinerWhat;
  final TextEditingController oneLinerInput;
  final TextEditingController oneLinerOutput;
  final TextEditingController oneLinerOldWay;

  BizUniqueMechanismDraft(BizUniqueMechanism? initial)
      : nameOptions = List.generate(
          5,
          (i) => TextEditingController(
            text: (initial?.nameOptions.length ?? 0) > i
                ? initial!.nameOptions[i]
                : '',
          ),
        ),
        chosenName = TextEditingController(text: initial?.chosenName ?? ''),
        chosenSuffix = initial?.chosenSuffix.isNotEmpty == true
            ? initial!.chosenSuffix
            : 'OS',
        whyDifferentNewApproach = TextEditingController(
          text: initial?.whyDifferentNewApproach ?? '',
        ),
        whyDifferentHardToCompare = TextEditingController(
          text: initial?.whyDifferentHardToCompare ?? '',
        ),
        whyDifferentNotJustAutomation = TextEditingController(
          text: initial?.whyDifferentNotJustAutomation ?? '',
        ),
        oneLinerMechanism = TextEditingController(
          text: initial?.oneLinerMechanism ?? '',
        ),
        oneLinerWhat = TextEditingController(text: initial?.oneLinerWhat ?? ''),
        oneLinerInput = TextEditingController(text: initial?.oneLinerInput ?? ''),
        oneLinerOutput = TextEditingController(
          text: initial?.oneLinerOutput ?? '',
        ),
        oneLinerOldWay = TextEditingController(
          text: initial?.oneLinerOldWay ?? '',
        );

  String get formattedChosenName {
    final base = chosenName.text.trim();
    if (base.isEmpty) return '';
    if (base.toUpperCase().endsWith(chosenSuffix)) return '$base™';
    return '$base $chosenSuffix™';
  }

  void syncChosenToMechanism() {
    final formatted = formattedChosenName;
    if (formatted.isNotEmpty) {
      oneLinerMechanism.text = formatted;
    }
  }

  BizUniqueMechanism toModel() => BizUniqueMechanism(
    nameOptions: [for (final c in nameOptions) c.text.trim()],
    chosenName: chosenName.text.trim(),
    chosenSuffix: chosenSuffix,
    whyDifferentNewApproach: whyDifferentNewApproach.text.trim(),
    whyDifferentHardToCompare: whyDifferentHardToCompare.text.trim(),
    whyDifferentNotJustAutomation: whyDifferentNotJustAutomation.text.trim(),
    oneLinerMechanism: oneLinerMechanism.text.trim(),
    oneLinerWhat: oneLinerWhat.text.trim(),
    oneLinerInput: oneLinerInput.text.trim(),
    oneLinerOutput: oneLinerOutput.text.trim(),
    oneLinerOldWay: oneLinerOldWay.text.trim(),
  );

  Map<String, dynamic> toJson() => toModel().toJson();

  void dispose() {
    for (final c in nameOptions) {
      c.dispose();
    }
    chosenName.dispose();
    whyDifferentNewApproach.dispose();
    whyDifferentHardToCompare.dispose();
    whyDifferentNotJustAutomation.dispose();
    oneLinerMechanism.dispose();
    oneLinerWhat.dispose();
    oneLinerInput.dispose();
    oneLinerOutput.dispose();
    oneLinerOldWay.dispose();
  }
}

// ============================================================================
// TAB: MECANISMO ÚNICO
// ============================================================================

class InfraUniqueMechanismTab extends StatefulWidget {
  final BizUniqueMechanismDraft draft;

  const InfraUniqueMechanismTab({
    super.key,
    required this.draft,
  });

  @override
  State<InfraUniqueMechanismTab> createState() => _InfraUniqueMechanismTabState();
}

class _InfraUniqueMechanismTabState extends State<InfraUniqueMechanismTab> {
  @override
  Widget build(BuildContext context) {
    const accentColor = Color(0xFFA78BFA);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Card Superior: A identidade da sua solução (igual à imagem 2) ──
        _buildHeaderCard(),
        const SizedBox(height: 20),

        // ── Seção A: Name the Mechanism (5 opções) ──
        _buildSectionCard(
          badge: 'SEÇÃO A',
          title: 'A · Name the Mechanism',
          subtitle: 'Explore 5 alternativas de nomes para testar sonoridade, autoridade e memorabilidade.',
          icon: Icons.lightbulb_outline_rounded,
          accentColor: accentColor,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < 5; i++) ...[
                Row(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                        border: Border.all(color: accentColor.withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        '${i + 1}',
                        style: alnText(11, weight: FontWeight.w800, color: accentColor),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: widget.draft.nameOptions[i],
                        style: alnText(13),
                        decoration: alnInputDecoration(
                          label: 'Opção ${i + 1} · Nome do Mecanismo',
                          hint: i == 0
                              ? 'Ex.: OdontoFlow'
                              : i == 1
                                  ? 'Ex.: DentalGrowth Protocol'
                                  : i == 2
                                      ? 'Ex.: SmileCadence Engine'
                                      : 'Opção alternativa...',
                        ).copyWith(isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: accentColor,
                      ),
                      onPressed: () {
                        final val = widget.draft.nameOptions[i].text.trim();
                        if (val.isNotEmpty) {
                          setState(() {
                            widget.draft.chosenName.text = val;
                            widget.draft.syncChosenToMechanism();
                          });
                        }
                      },
                      child: const Text('Escolher'),
                    ),
                  ],
                ),
                if (i < 4) const SizedBox(height: 10),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),

        // ── Seção B: Nome escolhido + Sufixos ──
        _buildSectionCard(
          badge: 'SEÇÃO B',
          title: 'B · Nome escolhido',
          subtitle: 'Selecione o sufixo de autoridade que melhor posiciona seu mecanismo perante o cliente.',
          icon: Icons.verified_rounded,
          accentColor: const Color(0xFF38BDF8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: widget.draft.chosenName,
                onChanged: (_) {
                  setState(() => widget.draft.syncChosenToMechanism());
                },
                style: alnText(14, weight: FontWeight.w800),
                decoration: alnInputDecoration(
                  label: 'Nome principal do mecanismo',
                  hint: 'Ex.: OdontoFlow, BarberScale, ClinicaPulse...',
                ),
              ),
              const SizedBox(height: 14),

              Text(
                'Sufixo de Autoridade (SYSTEM · ENGINE · PROTOCOL · OS · METHOD · FRAMEWORK):',
                style: alnText(11.5, weight: FontWeight.w700, color: kAlnTextSec),
              ),
              const SizedBox(height: 8),

              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final suffix in BizUniqueMechanism.defaultSuffixes)
                    _buildSuffixChip(suffix),
                ],
              ),
              const SizedBox(height: 12),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F1117),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF222634)),
                ),
                child: Row(
                  children: [
                    Text('Nome final gerado: ', style: alnText(12, color: kAlnTextSec)),
                    Text(
                      widget.draft.formattedChosenName.isNotEmpty
                          ? widget.draft.formattedChosenName
                          : 'A definir...',
                      style: alnText(13, weight: FontWeight.w800, color: const Color(0xFF38BDF8)),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: const Color(0xFF38BDF8),
                      ),
                      onPressed: () {
                        setState(() => widget.draft.syncChosenToMechanism());
                      },
                      icon: const Icon(Icons.sync_rounded, size: 15),
                      label: const Text('Aplicar no One-liner'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // ── Seção C: Why it's different ──
        _buildSectionCard(
          badge: 'SEÇÃO C',
          title: 'C · Why it\'s different',
          subtitle: 'Argumentos de defesa e proposta contra soluções genéricas e comoditização.',
          icon: Icons.compare_arrows_rounded,
          accentColor: const Color(0xFF10B981),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: widget.draft.whyDifferentNewApproach,
                maxLines: 3,
                style: alnText(13),
                decoration: alnInputDecoration(
                  label: 'O que existe de novo nessa abordagem?',
                  hint: 'Ex.: Não é apenas um chatbot que responde perguntas, é um agente de fechamento que classifica a objeção e reativa orçamentos parados...',
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: widget.draft.whyDifferentHardToCompare,
                maxLines: 3,
                style: alnText(13),
                decoration: alnInputDecoration(
                  label: 'O que torna a solução difícil de comparar diretamente?',
                  hint: 'Ex.: Está acoplada ao histórico do prontuário/CRM e tem uma cadência pré-calibrada para clínicas odontológicas que ninguém vende avulso...',
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: widget.draft.whyDifferentNotJustAutomation,
                maxLines: 3,
                style: alnText(13),
                decoration: alnInputDecoration(
                  label: 'Por que o cliente compraria isso em vez de "uma automação"?',
                  hint: 'Ex.: Porque automação apenas move dados; o nosso mecanismo assume a responsabilidade de fechar tratamentos e gerar receita na cadeira...',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // ── Seção D: One-liner — como o mecanismo funciona? (Mad-libs igual à imagem 1) ──
        _buildOneLinerCard(),
      ],
    );
  }

  Widget _buildSuffixChip(String suffix) {
    final isSelected = widget.draft.chosenSuffix == suffix;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () {
        setState(() {
          widget.draft.chosenSuffix = suffix;
          widget.draft.syncChosenToMechanism();
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF38BDF8).withValues(alpha: 0.18)
              : const Color(0xFF11141C),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? const Color(0xFF38BDF8) : const Color(0xFF222634),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Text(
          suffix,
          style: alnText(
            11.5,
            weight: isSelected ? FontWeight.w800 : FontWeight.w600,
            color: isSelected ? Colors.white : kAlnTextSec,
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderCard() {
    const bgDark = Color(0xFF140D22);
    const borderPurple = Color(0xFF381F54);
    const accentPurple = Color(0xFFA78BFA);

    return AnimatedBuilder(
      animation: Listenable.merge([
        widget.draft.chosenName,
        widget.draft.oneLinerMechanism,
        widget.draft.oneLinerInput,
        widget.draft.oneLinerOutput,
      ]),
      builder: (context, _) {
        final mechName = widget.draft.oneLinerMechanism.text.trim().isNotEmpty
            ? widget.draft.oneLinerMechanism.text.trim()
            : (widget.draft.formattedChosenName.isNotEmpty
                ? widget.draft.formattedChosenName
                : 'OdontoFlow OS™');
        final inText = widget.draft.oneLinerInput.text.trim().isNotEmpty
            ? widget.draft.oneLinerInput.text.trim()
            : 'orçamentos parados e pacientes hesitantes';
        final outText = widget.draft.oneLinerOutput.text.trim().isNotEmpty
            ? widget.draft.oneLinerOutput.text.trim()
            : 'tratamentos fechados e cadeiras ocupadas';

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
          decoration: BoxDecoration(
            color: bgDark,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderPurple, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'DÊ NOME À TRANSFORMAÇÃO.',
                style: alnText(
                  10.5,
                  weight: FontWeight.w800,
                  color: accentPurple.withValues(alpha: 0.85),
                  spacing: 2.0,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'A identidade da sua solução',
                style: alnText(
                  22,
                  weight: FontWeight.w800,
                  color: Colors.white,
                  spacing: -0.4,
                ),
              ),
              const SizedBox(height: 22),

              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Ícone Orbital Geométrico Estilizado
                  _buildOrbitalGlyph(accentPurple),
                  const SizedBox(width: 22),

                  // Dados do Mecanismo
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SEU MECANISMO',
                          style: alnText(
                            10,
                            weight: FontWeight.w800,
                            color: accentPurple.withValues(alpha: 0.7),
                            spacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          mechName,
                          style: alnText(
                            23,
                            weight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                inText,
                                style: alnText(
                                  12.5,
                                  color: const Color(0xFFCBD5E1),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              child: Text(
                                '→',
                                style: alnText(
                                  14,
                                  color: accentPurple,
                                  weight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Flexible(
                              child: Text(
                                outText,
                                style: alnText(
                                  12.5,
                                  color: const Color(0xFFCBD5E1),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),
              const Divider(height: 1, color: Color(0xFF2D1B44)),
              const SizedBox(height: 14),

              Text(
                'O nome ganha força quando explica como você produz o resultado.',
                style: alnText(
                  12,
                  color: const Color(0xFF94A3B8).withValues(alpha: 0.8),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static Widget _buildOrbitalGlyph(Color color) {
    return SizedBox(
      width: 78,
      height: 78,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Anel elíptico 1 inclinado
          Transform.rotate(
            angle: math.pi / 4,
            child: Container(
              width: 72,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(100),
                border: Border.all(color: color.withValues(alpha: 0.35), width: 1.2),
              ),
            ),
          ),
          // Anel elíptico 2 inclinado no sentido oposto
          Transform.rotate(
            angle: -math.pi / 4,
            child: Container(
              width: 72,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(100),
                border: Border.all(color: color.withValues(alpha: 0.35), width: 1.2),
              ),
            ),
          ),
          // Squircle central
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: color.withValues(alpha: 0.5)),
            ),
            child: Icon(Icons.auto_awesome, color: color, size: 22),
          ),
        ],
      ),
    );
  }

  Widget _buildOneLinerCard() {
    const bgDark = Color(0xFF140D22);
    const borderPurple = Color(0xFF381F54);
    const accentPurple = Color(0xFFA78BFA);

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: bgDark,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderPurple),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: accentPurple.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'SEÇÃO D',
                  style: alnText(10, weight: FontWeight.w800, color: accentPurple),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'D · One-liner — como o mecanismo funciona?',
                  style: alnText(14.5, weight: FontWeight.w800, color: Colors.white),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Preencha as lacunas da frase-mestra para articular a proposição de valor da sua solução.',
            style: alnText(12, color: kAlnTextSec),
          ),
          const SizedBox(height: 22),

          // Área Mad-libs exatamente igual à imagem 1
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
            decoration: BoxDecoration(
              color: const Color(0xFF0F0B18),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF2E1C44)),
            ),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 18,
              children: [
                _buildSentenceLabel('O'),
                _buildInlineBlank(
                  controller: widget.draft.oneLinerMechanism,
                  subLabel: 'o mecanismo',
                  hint: 'OdontoFlow OS™',
                  minWidth: 170,
                ),
                _buildSentenceLabel('utiliza'),
                _buildInlineBlank(
                  controller: widget.draft.oneLinerWhat,
                  subLabel: 'o quê',
                  hint: 'agentes conversacionais',
                  minWidth: 190,
                ),
                _buildSentenceLabel('para transformar'),
                _buildInlineBlank(
                  controller: widget.draft.oneLinerInput,
                  subLabel: 'input',
                  hint: 'orçamentos parados e pacientes hesitantes',
                  minWidth: 240,
                ),
                _buildSentenceLabel('em'),
                _buildInlineBlank(
                  controller: widget.draft.oneLinerOutput,
                  subLabel: 'resultado',
                  hint: 'tratamentos fechados e cadeiras ocupadas',
                  minWidth: 230,
                ),
                _buildSentenceLabel(', sem depender de'),
                _buildInlineBlank(
                  controller: widget.draft.oneLinerOldWay,
                  subLabel: 'método antigo',
                  hint: 'secretárias sobrecarregadas',
                  minWidth: 190,
                ),
                _buildSentenceLabel('.'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSentenceLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.firaCode(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: Colors.white,
      ),
    );
  }

  Widget _buildInlineBlank({
    required TextEditingController controller,
    required String subLabel,
    required String hint,
    required double minWidth,
  }) {
    const accentColor = Color(0xFFA78BFA);

    return IntrinsicWidth(
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: minWidth),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: controller,
              onChanged: (_) => setState(() {}),
              textAlign: TextAlign.center,
              style: GoogleFonts.firaCode(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: const Color(0xFFC084FC),
              ),
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                hintText: hint,
                hintStyle: GoogleFonts.firaCode(
                  fontSize: 12,
                  color: const Color(0xFF64748B),
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
            Container(
              height: 1.2,
              color: accentColor.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 3),
            Text(
              subLabel,
              textAlign: TextAlign.center,
              style: alnText(
                10,
                weight: FontWeight.w600,
                color: accentColor.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required String badge,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
    required Widget child,
  }) {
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
                  border: Border.all(color: accentColor.withValues(alpha: 0.35)),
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
                      style: alnText(15, weight: FontWeight.w800, color: Colors.white),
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
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}


