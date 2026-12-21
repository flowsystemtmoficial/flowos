import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/convex_client.dart';
import 'company_map.dart';

const ddraLabels = {
  'ddra_dor': 'DOR · O problema incomoda de verdade? (1 a 5)',
  'ddra_dinheiro': 'DINHEIRO · Resolver gera ou economiza caixa? (1 a 5)',
  'ddra_repeticao': 'REPETIÇÃO · Acontece igual em empresas parecidas? (1 a 5)',
  'ddra_acesso': 'ACESSO · Você chega em quem assina o contrato? (1 a 5)',
};

/// Mecanismo D.D.R.A de Validação e Priorização de Verticais de Mercado.
/// Regra fatal: Corte qualquer vertical com acesso abaixo de três, mesmo com as outras notas altas.
class DdraScore {
  final int dor;
  final int dinheiro;
  final int repeticao;
  final int acesso;

  const DdraScore({
    this.dor = 0,
    this.dinheiro = 0,
    this.repeticao = 0,
    this.acesso = 0,
  });

  bool get temNotas => dor > 0 || dinheiro > 0 || repeticao > 0 || acesso > 0;
  int get total => dor + dinheiro + repeticao + acesso;
  double get media => total / 4.0;

  /// REGRA FATAL DO MECANISMO D.D.R.A:
  /// Corte qualquer vertical com acesso abaixo de três, mesmo com as outras notas altas.
  bool get cortado => acesso > 0 && acesso < 3;

  String get statusTexto {
    if (!temNotas) return 'D.D.R.A: Não avaliado';
    if (cortado) return '🚫 VERTICAL CORTADA (Acesso < 3)';
    if (total >= 17) return '💎 MERCADO OURO ($total/20)';
    if (total >= 14) return '⚡ MERCADO FORTE ($total/20)';
    if (total >= 11) return '⚠️ MERCADO MODERADO ($total/20)';
    return '❌ MERCADO NÃO RECOMENDADO ($total/20)';
  }

  Color get statusCor {
    if (!temNotas) return const Color(0xFF94A3B8);
    if (cortado) return const Color(0xFFEF4444);
    if (total >= 17) return const Color(0xFF10B981);
    if (total >= 14) return const Color(0xFF38BDF8);
    if (total >= 11) return const Color(0xFFFBBF24);
    return const Color(0xFFF87171);
  }

  factory DdraScore.fromDetails(Map<dynamic, dynamic> details) {
    int parse(dynamic v) {
      if (v is int) return v.clamp(0, 5);
      if (v is num) return v.toInt().clamp(0, 5);
      if (v is String) return int.tryParse(v.trim())?.clamp(0, 5) ?? 0;
      return 0;
    }

    return DdraScore(
      dor: parse(details['ddra_dor']),
      dinheiro: parse(details['ddra_dinheiro']),
      repeticao: parse(details['ddra_repeticao']),
      acesso: parse(details['ddra_acesso']),
    );
  }
}

const marketCriteriaLabels = {
  'urgencia': '1. URGÊNCIA (Dói toda semana?)',
  'poder_compra': '2. PODER DE COMPRA (Tem caixa para setup + SaaS?)',
  'demanda_existente': '3. DEMANDA EXISTENTE (Já gasta tentando resolver?)',
  'acessibilidade': '4. ACESSIBILIDADE (Chega até o decisor?)',
  'repetibilidade': '5. REPETIBILIDADE (Dá para produtizar?)',
};

const teseMarketLabels = {
  'tese_mercado': '1. Mercado · Quem já investe ou atua no segmento',
  'tese_problema': '2. Problema · O que eles perdem ou sofrem hoje',
  'tese_causa': '3. Causa · Causa raiz por trás do problema',
  'tese_mecanismo': '4. Mecanismo · Infraestrutura/solução única que resolve',
  'tese_resultado': '5. Resultado · Ganho direto e transformação mensurável',
};

class MarketThesisItem {
  final int step;
  final String title;
  final String subtitle;
  final String description;
  final bool isHighlight;

  const MarketThesisItem({
    required this.step,
    required this.title,
    required this.subtitle,
    required this.description,
    this.isHighlight = false,
  });
}

class MarketThesis {
  final String mercado;
  final String problema;
  final String causa;
  final String mecanismo;
  final String resultado;

  const MarketThesis({
    required this.mercado,
    required this.problema,
    required this.causa,
    required this.mecanismo,
    required this.resultado,
  });

  bool get hasContent =>
      mercado.isNotEmpty ||
      problema.isNotEmpty ||
      causa.isNotEmpty ||
      mecanismo.isNotEmpty ||
      resultado.isNotEmpty;

  factory MarketThesis.fromDetails(Map<dynamic, dynamic> details, String fallbackName) {
    String getVal(String key) => '${details[key] ?? ''}'.trim();

    final m = getVal('tese_mercado').isNotEmpty
        ? getVal('tese_mercado')
        : (getVal('niches').isNotEmpty
            ? getVal('niches')
            : (getVal('audience').isNotEmpty
                ? getVal('audience')
                : (fallbackName.isNotEmpty ? fallbackName : '')));

    final p = getVal('tese_problema').isNotEmpty
        ? getVal('tese_problema')
        : (getVal('pains').isNotEmpty
            ? getVal('pains')
            : (getVal('onde_dinheiro_perdido').isNotEmpty
                ? getVal('onde_dinheiro_perdido')
                : ''));

    final c = getVal('tese_causa').isNotEmpty
        ? getVal('tese_causa')
        : (getVal('top_player_vs_mediano').isNotEmpty
            ? getVal('top_player_vs_mediano')
            : (getVal('notes').isNotEmpty ? getVal('notes') : ''));

    final mec = getVal('tese_mecanismo').isNotEmpty
        ? getVal('tese_mecanismo')
        : (getVal('channels').isNotEmpty
            ? getVal('channels')
            : (getVal('description').isNotEmpty ? getVal('description') : ''));

    final r = getVal('tese_resultado').isNotEmpty
        ? getVal('tese_resultado')
        : (getVal('evidence').isNotEmpty ? getVal('evidence') : '');

    return MarketThesis(
      mercado: m,
      problema: p,
      causa: c,
      mecanismo: mec,
      resultado: r,
    );
  }

  List<MarketThesisItem> toItems() => [
    MarketThesisItem(
      step: 1,
      title: 'Mercado',
      subtitle: 'Quem é o nicho que já investe ou atua?',
      description: mercado.isNotEmpty
          ? mercado
          : 'Clínicas que já investem em tráfego pago.',
    ),
    MarketThesisItem(
      step: 2,
      title: 'Problema',
      subtitle: 'O que eles estão perdendo ou qual dor sentem?',
      description: problema.isNotEmpty
          ? problema
          : 'Perdem leads que já foram pagos.',
      isHighlight: true,
    ),
    MarketThesisItem(
      step: 3,
      title: 'Causa',
      subtitle: 'Qual é a causa raiz desse problema?',
      description: causa.isNotEmpty
          ? causa
          : 'Demora no primeiro contato e ausência de follow-up.',
    ),
    MarketThesisItem(
      step: 4,
      title: 'Mecanismo',
      subtitle: 'Qual infraestrutura ou solução resolve a causa?',
      description: mecanismo.isNotEmpty
          ? mecanismo
          : 'Infraestrutura comercial operada por IA.',
    ),
    MarketThesisItem(
      step: 5,
      title: 'Resultado',
      subtitle: 'Qual é a transformação ou ganho direto?',
      description: resultado.isNotEmpty
          ? resultado
          : 'Mais agendamentos sobre o mesmo volume de leads.',
    ),
  ];
}

// ============================================================================
// CONTEXTO DO SETOR, JORNADA DO MERCADO (ATRAI -> FIDELIZA) E NICHOS (3 ABAS)
// ============================================================================

const kOpportunitySimulatorTitle = 'Quanto vale converter um pouco melhor?';
const kOpportunitySimulatorSubtitle =
    'Use os números da operação. A conta mostra a contribuição adicional de uma melhora hipotética na conversão.';
const kOpportunitySimulatorDisclaimer =
    'Hipótese de cenário, não previsão ou promessa. A margem deve descontar os custos variáveis da venda. O resultado ainda não desconta implantação, mensalidade e operação da solução.';
const kDefaultImplementationText =
    'Mapear o processo, conectar os canais e colocar o fluxo em operação.';
const kDefaultRecurrenceText =
    'Acompanhar o resultado, manter integrações e melhorar a operação.';

class MarketSectorStat {
  final String value;
  final String label;

  const MarketSectorStat({
    required this.value,
    required this.label,
  });

  Map<String, dynamic> toJson() => {
    'value': value.trim(),
    'label': label.trim(),
  };

  factory MarketSectorStat.fromJson(Map<dynamic, dynamic> json) => MarketSectorStat(
    value: '${json['value'] ?? ''}'.trim(),
    label: '${json['label'] ?? ''}'.trim(),
  );
}

const kDefaultSectorStats = <MarketSectorStat>[
  MarketSectorStat(value: '+500 mil', label: 'clínicas e consultórios'),
  MarketSectorStat(value: '+70 mil', label: 'estúdios e academias'),
  MarketSectorStat(value: '+90 mil', label: 'farmácias no Brasil'),
  MarketSectorStat(value: '30%', label: 'de no-show médio na agenda'),
];

class MarketValueChainStage {
  final String key;
  final String title;
  final List<String> items;

  const MarketValueChainStage({
    required this.key,
    required this.title,
    required this.items,
  });

  String get joinedItems => items.join(' · ');

  MarketValueChainStage copyWith({List<String>? items}) => MarketValueChainStage(
    key: key,
    title: title,
    items: items ?? this.items,
  );

  Map<String, dynamic> toJson() => {
    'key': key,
    'title': title,
    'items': items,
  };
}

const kLegacyAutoSeededValueChainItems = <String>{
  'anúncio local',
  'seo de bairro',
  'conteúdo de autoridade',
  'whatsapp',
  'formulário',
  'agenda online',
  'qualificação por ia',
  'encaixe inteligente',
  'confirmação ativa',
  'pré-consulta guiada',
  'prontuário organizado',
  'pós-atendimento',
  'protocolo de retorno',
  'recall automático',
  'programa de recorrência',
};

const kDefaultValueChainStages = <MarketValueChainStage>[
  MarketValueChainStage(
    key: 'atrai',
    title: 'Atrai',
    items: [],
  ),
  MarketValueChainStage(
    key: 'captura',
    title: 'Captura',
    items: [],
  ),
  MarketValueChainStage(
    key: 'converte',
    title: 'Converte',
    items: [],
  ),
  MarketValueChainStage(
    key: 'entrega',
    title: 'Entrega',
    items: [],
  ),
  MarketValueChainStage(
    key: 'fideliza',
    title: 'Fideliza',
    items: [],
  ),
];

/// Item dentro de "ONDE O NEGÓCIO PERDE VALOR" na aba Oportunidade do Nicho.
class MarketValueLossItem {
  final String title;
  final String businessEffect;
  final String aiInvestigation;
  final String focus;

  const MarketValueLossItem({
    required this.title,
    required this.businessEffect,
    required this.aiInvestigation,
    this.focus = '',
  });

  Map<String, dynamic> toJson() => {
    'title': title.trim(),
    'business_effect': businessEffect.trim(),
    'ai_investigation': aiInvestigation.trim(),
    'focus': focus.trim(),
  };

  factory MarketValueLossItem.fromJson(Map<dynamic, dynamic> json) =>
      MarketValueLossItem(
        title: '${json['title'] ?? ''}'.trim(),
        businessEffect:
            '${json['business_effect'] ?? json['efeito_no_negocio'] ?? ''}'
                .trim(),
        aiInvestigation:
            '${json['ai_investigation'] ?? json['onde_investigar_ia'] ?? ''}'
                .trim(),
        focus: '${json['focus'] ?? json['foco'] ?? ''}'.trim(),
      );
}

/// Item dentro de "QUEM PRECISA ENXERGAR ESSE VALOR" na aba Oportunidade do Nicho.
class MarketStakeholderItem {
  final String role;
  final String perception;

  const MarketStakeholderItem({
    required this.role,
    required this.perception,
  });

  Map<String, dynamic> toJson() => {
    'role': role.trim(),
    'perception': perception.trim(),
  };

  factory MarketStakeholderItem.fromJson(Map<dynamic, dynamic> json) =>
      MarketStakeholderItem(
        role: '${json['role'] ?? ''}'.trim(),
        perception: '${json['perception'] ?? ''}'.trim(),
      );
}

/// Aba 1 do Nicho: Oportunidade
class MarketNicheOpportunity {
  final String thesis;
  final List<MarketValueLossItem> valueLosses;
  final List<MarketStakeholderItem> stakeholders;

  const MarketNicheOpportunity({
    this.thesis = '',
    this.valueLosses = const [],
    this.stakeholders = const [],
  });

  MarketNicheOpportunity copyWith({
    String? thesis,
    List<MarketValueLossItem>? valueLosses,
    List<MarketStakeholderItem>? stakeholders,
  }) => MarketNicheOpportunity(
    thesis: thesis ?? this.thesis,
    valueLosses: valueLosses ?? this.valueLosses,
    stakeholders: stakeholders ?? this.stakeholders,
  );

  Map<String, dynamic> toJson() => {
    'thesis': thesis.trim(),
    'value_losses': valueLosses.map((e) => e.toJson()).toList(),
    'stakeholders': stakeholders.map((e) => e.toJson()).toList(),
  };

  factory MarketNicheOpportunity.fromJson(Map<dynamic, dynamic>? json) {
    if (json == null) return const MarketNicheOpportunity();
    final rawLosses = json['value_losses'];
    final rawStakeholders = json['stakeholders'];
    return MarketNicheOpportunity(
      thesis: '${json['thesis'] ?? ''}'.trim(),
      valueLosses: rawLosses is List
          ? rawLosses
                .whereType<Map>()
                .map(MarketValueLossItem.fromJson)
                .where(
                  (e) =>
                      e.title.isNotEmpty ||
                      e.businessEffect.isNotEmpty ||
                      e.aiInvestigation.isNotEmpty ||
                      e.focus.isNotEmpty,
                )
                .toList()
          : const [],
      stakeholders: rawStakeholders is List
          ? rawStakeholders
                .whereType<Map>()
                .map(MarketStakeholderItem.fromJson)
                .where((e) => e.role.isNotEmpty || e.perception.isNotEmpty)
                .toList()
          : const [],
    );
  }

  factory MarketNicheOpportunity.defaults([String nicheName = '']) =>
      const MarketNicheOpportunity();
}

/// Etapa numerada dentro de "UMA OPERAÇÃO, DO INÍCIO AO FIM" na aba Solução.
class MarketOperationStep {
  final String code;
  final String title;
  final String description;

  const MarketOperationStep({
    required this.code,
    required this.title,
    required this.description,
  });

  MarketOperationStep copyWith({String? description, String? title}) =>
      MarketOperationStep(
        code: code,
        title: title ?? this.title,
        description: description ?? this.description,
      );

  Map<String, dynamic> toJson() => {
    'code': code,
    'title': title,
    'description': description.trim(),
  };

  factory MarketOperationStep.fromJson(
    Map<dynamic, dynamic> json,
    MarketOperationStep fallback,
  ) => MarketOperationStep(
    code: '${json['code'] ?? fallback.code}'.trim(),
    title: '${json['title'] ?? fallback.title}'.trim(),
    description: '${json['description'] ?? ''}'.trim(),
  );
}

const kDefaultOperationSteps = <MarketOperationStep>[
  MarketOperationStep(
    code: '01',
    title: 'CONTEXTO',
    description:
        'Identifica a origem do contato, histórico do cliente e motivo do atendimento logo na chegada.',
  ),
  MarketOperationStep(
    code: '02',
    title: 'QUALIFICAÇÃO',
    description:
        'Levanta necessidade, urgência, perfil e disponibilidade sem atrito por IA.',
  ),
  MarketOperationStep(
    code: '03',
    title: 'PRÓXIMO PASSO',
    description:
        'Conduz diretamente ao agendamento, orçamento ou handoff humano com resumo pronto.',
  ),
  MarketOperationStep(
    code: '04',
    title: 'ACOMPANHAMENTO',
    description:
        'Executa confirmação ativa, instruções pré-atendimento e recuperação de ausências.',
  ),
  MarketOperationStep(
    code: '05',
    title: 'CONTINUIDADE',
    description:
        'Aciona pós-atendimento, protocolo de retorno e programa de recorrência.',
  ),
];

const kEmptyOperationSteps = <MarketOperationStep>[
  MarketOperationStep(code: '01', title: 'CONTEXTO', description: ''),
  MarketOperationStep(code: '02', title: 'QUALIFICAÇÃO', description: ''),
  MarketOperationStep(code: '03', title: 'PRÓXIMO PASSO', description: ''),
  MarketOperationStep(code: '04', title: 'ACOMPANHAMENTO', description: ''),
  MarketOperationStep(code: '05', title: 'CONTINUIDADE', description: ''),
];

/// Aba 2 do Nicho: Solução
class MarketNicheSolution {
  final List<MarketOperationStep> operationSteps;
  final String whatToSell;
  final String startWithCut;
  final String trackResult;
  final List<String> firstConversationQuestions;

  const MarketNicheSolution({
    this.operationSteps = kEmptyOperationSteps,
    this.whatToSell = '',
    this.startWithCut = '',
    this.trackResult = '',
    this.firstConversationQuestions = const [],
  });

  MarketNicheSolution copyWith({
    List<MarketOperationStep>? operationSteps,
    String? whatToSell,
    String? startWithCut,
    String? trackResult,
    List<String>? firstConversationQuestions,
  }) => MarketNicheSolution(
    operationSteps: operationSteps ?? this.operationSteps,
    whatToSell: whatToSell ?? this.whatToSell,
    startWithCut: startWithCut ?? this.startWithCut,
    trackResult: trackResult ?? this.trackResult,
    firstConversationQuestions:
        firstConversationQuestions ?? this.firstConversationQuestions,
  );

  Map<String, dynamic> toJson() => {
    'operation_steps': operationSteps.map((e) => e.toJson()).toList(),
    'what_to_sell': whatToSell.trim(),
    'start_with_cut': startWithCut.trim(),
    'track_result': trackResult.trim(),
    'first_conversation_questions': firstConversationQuestions
        .map((q) => q.trim())
        .where((q) => q.isNotEmpty)
        .toList(),
  };

  factory MarketNicheSolution.fromJson(Map<dynamic, dynamic>? json) {
    if (json == null) return const MarketNicheSolution();
    final rawSteps = json['operation_steps'];
    final steps = <MarketOperationStep>[];
    for (int i = 0; i < kEmptyOperationSteps.length; i++) {
      final def = kEmptyOperationSteps[i];
      if (rawSteps is List && i < rawSteps.length && rawSteps[i] is Map) {
        steps.add(MarketOperationStep.fromJson(rawSteps[i] as Map, def));
      } else {
        steps.add(def);
      }
    }
    final rawQuestions = json['first_conversation_questions'];
    return MarketNicheSolution(
      operationSteps: steps,
      whatToSell:
          '${json['what_to_sell'] ?? json['o_que_vender'] ?? ''}'.trim(),
      startWithCut: '${json['start_with_cut'] ?? ''}'.trim(),
      trackResult: '${json['track_result'] ?? ''}'.trim(),
      firstConversationQuestions: rawQuestions is List
          ? rawQuestions
                .map((e) => '$e'.trim())
                .where((e) => e.isNotEmpty)
                .toList()
          : const [],
    );
  }

  factory MarketNicheSolution.defaults() => const MarketNicheSolution();
}

/// Aba 3 do Nicho: A conta (Simulador de Oportunidade + Implantação e Recorrência)
class MarketNicheAccount {
  final double monthlyOpportunities;
  final double conversionImprovementPercent;
  final double contributionMarginPerSale;
  final String implementationDescription;
  final String recurrenceDescription;

  const MarketNicheAccount({
    this.monthlyOpportunities = 0,
    this.conversionImprovementPercent = 0,
    this.contributionMarginPerSale = 0,
    this.implementationDescription = '',
    this.recurrenceDescription = '',
  });

  double get additionalSalesPerMonth =>
      (monthlyOpportunities < 0 ? 0 : monthlyOpportunities) *
      ((conversionImprovementPercent < 0 ? 0 : conversionImprovementPercent) /
          100.0);

  double get additionalContributionPerMonth =>
      additionalSalesPerMonth *
      (contributionMarginPerSale < 0 ? 0 : contributionMarginPerSale);

  MarketNicheAccount copyWith({
    double? monthlyOpportunities,
    double? conversionImprovementPercent,
    double? contributionMarginPerSale,
    String? implementationDescription,
    String? recurrenceDescription,
  }) => MarketNicheAccount(
    monthlyOpportunities: monthlyOpportunities ?? this.monthlyOpportunities,
    conversionImprovementPercent:
        conversionImprovementPercent ?? this.conversionImprovementPercent,
    contributionMarginPerSale:
        contributionMarginPerSale ?? this.contributionMarginPerSale,
    implementationDescription:
        implementationDescription ?? this.implementationDescription,
    recurrenceDescription: recurrenceDescription ?? this.recurrenceDescription,
  );

  Map<String, dynamic> toJson() => {
    'monthly_opportunities': monthlyOpportunities,
    'conversion_improvement_percent': conversionImprovementPercent,
    'contribution_margin_per_sale': contributionMarginPerSale,
    'implementation_description': implementationDescription.trim(),
    'recurrence_description': recurrenceDescription.trim(),
  };

  factory MarketNicheAccount.fromJson(Map<dynamic, dynamic>? json) {
    if (json == null) return const MarketNicheAccount();
    double parseNum(dynamic val, double fallback) {
      if (val is num) return val.toDouble();
      if (val is String) {
        return double.tryParse(val.trim().replaceAll(',', '.')) ?? fallback;
      }
      return fallback;
    }

    final impl = '${json['implementation_description'] ?? ''}'.trim();
    final rec = '${json['recurrence_description'] ?? ''}'.trim();

    return MarketNicheAccount(
      monthlyOpportunities: parseNum(json['monthly_opportunities'], 0),
      conversionImprovementPercent: parseNum(
        json['conversion_improvement_percent'],
        0,
      ),
      contributionMarginPerSale: parseNum(
        json['contribution_margin_per_sale'],
        0,
      ),
      implementationDescription: impl,
      recurrenceDescription: rec,
    );
  }
}

/// Item de Ticket Médio de um Nicho (Serviço, Tipo/Frequência e Faixa de Valor).
class MarketTicketItem {
  final String label;
  final String type; // 'Único', 'Mensal', 'Anual'
  final String min;
  final String max;
  final String value; // composto para compatibilidade

  const MarketTicketItem({
    this.label = '',
    this.type = 'Único',
    this.min = '',
    this.max = '',
    this.value = '',
  });

  bool get isNotEmpty =>
      label.trim().isNotEmpty ||
      min.trim().isNotEmpty ||
      max.trim().isNotEmpty ||
      value.trim().isNotEmpty;

  String get formattedValue {
    if (min.trim().isNotEmpty && max.trim().isNotEmpty) {
      return '${min.trim()} a ${max.trim()}';
    } else if (min.trim().isNotEmpty) {
      return min.trim();
    } else if (max.trim().isNotEmpty) {
      return max.trim();
    }
    return value.trim();
  }

  Map<String, dynamic> toJson() => {
    'label': label.trim(),
    'type': type.trim().isEmpty ? 'Único' : type.trim(),
    'min': min.trim(),
    'max': max.trim(),
    'value': formattedValue,
  };

  factory MarketTicketItem.fromJson(Map<dynamic, dynamic>? json) {
    if (json == null) return const MarketTicketItem();
    final rawVal = '${json['value'] ?? json['valor'] ?? ''}'.trim();
    String min = '${json['min'] ?? ''}'.trim();
    String max = '${json['max'] ?? ''}'.trim();
    String type = '${json['type'] ?? json['tipo'] ?? 'Único'}'.trim();
    if (type.isEmpty) type = 'Único';

    if (min.isEmpty && max.isEmpty && rawVal.isNotEmpty) {
      if (rawVal.contains(' a ')) {
        final parts = rawVal.split(' a ');
        min = parts[0].replaceAll(RegExp(r'[^0-9.,]'), '').trim();
        max = parts.length > 1 ? parts[1].replaceAll(RegExp(r'[^0-9.,]'), '').trim() : '';
      } else if (rawVal.contains('-')) {
        final parts = rawVal.split('-');
        min = parts[0].replaceAll(RegExp(r'[^0-9.,]'), '').trim();
        max = parts.length > 1 ? parts[1].replaceAll(RegExp(r'[^0-9.,]'), '').trim() : '';
      } else {
        min = rawVal.replaceAll(RegExp(r'[^0-9.,]'), '').trim();
      }
    }

    return MarketTicketItem(
      label: '${json['label'] ?? json['nome'] ?? json['servico'] ?? ''}'.trim(),
      type: type,
      min: formatThousandsPtBr(min),
      max: formatThousandsPtBr(max),
      value: rawVal.isNotEmpty
          ? rawVal
          : (min.isNotEmpty
              ? (max.isNotEmpty ? '$min a $max' : min)
              : ''),
    );
  }
}

/// Formata números inteiros com separador de milhar no padrão brasileiro (ex.: 2000 -> 2.000, 480000 -> 480.000).
String formatThousandsPtBr(String input) {
  var digits = input.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return '';
  while (digits.length > 1 && digits.startsWith('0')) {
    digits = digits.substring(1);
  }
  final buffer = StringBuffer();
  final len = digits.length;
  for (int i = 0; i < len; i++) {
    if (i > 0 && (len - i) % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

/// Seção Market Data de um Nicho (Tabela/Critérios de Validação Econômica).
class MarketNicheMarketData {
  final String cidadeFoco;
  final String numEmpresasMin;
  final String numEmpresasMax;
  final String numEmpresas; // N° de negócios (composto / compatibilidade)
  final String crescimentoMin;
  final String crescimentoMax;
  final String crescimentoMercado; // Crescimento Anual (composto / compatibilidade)
  final String capacidadeMin;
  final String capacidadeMax;
  final String capacidadeMaxima; // Capacidade Máxima (composto / compatibilidade)
  final String receitaMin;
  final String receitaMax;
  final String receitaMediaAnual;
  final String ltvMin;
  final String ltvMax;
  final String ltvEstimado;
  final List<MarketTicketItem> tickets;
  final String ticketMedioAov;
  final String facilidadeEncontrar;
  final String facilidadeReunioes;
  final String potencialEconomico;

  const MarketNicheMarketData({
    this.cidadeFoco = '',
    this.numEmpresasMin = '',
    this.numEmpresasMax = '',
    this.numEmpresas = '',
    this.crescimentoMin = '',
    this.crescimentoMax = '',
    this.crescimentoMercado = '',
    this.capacidadeMin = '',
    this.capacidadeMax = '',
    this.capacidadeMaxima = '',
    this.receitaMin = '',
    this.receitaMax = '',
    this.receitaMediaAnual = '',
    this.ltvMin = '',
    this.ltvMax = '',
    this.ltvEstimado = '',
    this.tickets = const [],
    this.ticketMedioAov = '',
    this.facilidadeEncontrar = '',
    this.facilidadeReunioes = '',
    this.potencialEconomico = '',
  });

  bool get hasContent =>
      cidadeFoco.isNotEmpty ||
      numEmpresasMin.isNotEmpty ||
      numEmpresasMax.isNotEmpty ||
      numEmpresas.isNotEmpty ||
      crescimentoMin.isNotEmpty ||
      crescimentoMax.isNotEmpty ||
      crescimentoMercado.isNotEmpty ||
      capacidadeMin.isNotEmpty ||
      capacidadeMax.isNotEmpty ||
      capacidadeMaxima.isNotEmpty ||
      receitaMin.isNotEmpty ||
      receitaMax.isNotEmpty ||
      receitaMediaAnual.isNotEmpty ||
      ltvMin.isNotEmpty ||
      ltvMax.isNotEmpty ||
      ltvEstimado.isNotEmpty ||
      tickets.isNotEmpty ||
      ticketMedioAov.isNotEmpty ||
      facilidadeEncontrar.isNotEmpty ||
      facilidadeReunioes.isNotEmpty ||
      potencialEconomico.isNotEmpty;

  MarketNicheMarketData copyWith({
    String? cidadeFoco,
    String? numEmpresasMin,
    String? numEmpresasMax,
    String? numEmpresas,
    String? crescimentoMin,
    String? crescimentoMax,
    String? crescimentoMercado,
    String? capacidadeMin,
    String? capacidadeMax,
    String? capacidadeMaxima,
    String? receitaMin,
    String? receitaMax,
    String? receitaMediaAnual,
    String? ltvMin,
    String? ltvMax,
    String? ltvEstimado,
    List<MarketTicketItem>? tickets,
    String? ticketMedioAov,
    String? facilidadeEncontrar,
    String? facilidadeReunioes,
    String? potencialEconomico,
  }) => MarketNicheMarketData(
    cidadeFoco: cidadeFoco ?? this.cidadeFoco,
    numEmpresasMin: numEmpresasMin ?? this.numEmpresasMin,
    numEmpresasMax: numEmpresasMax ?? this.numEmpresasMax,
    numEmpresas: numEmpresas ?? this.numEmpresas,
    crescimentoMin: crescimentoMin ?? this.crescimentoMin,
    crescimentoMax: crescimentoMax ?? this.crescimentoMax,
    crescimentoMercado: crescimentoMercado ?? this.crescimentoMercado,
    capacidadeMin: capacidadeMin ?? this.capacidadeMin,
    capacidadeMax: capacidadeMax ?? this.capacidadeMax,
    capacidadeMaxima: capacidadeMaxima ?? this.capacidadeMaxima,
    receitaMin: receitaMin ?? this.receitaMin,
    receitaMax: receitaMax ?? this.receitaMax,
    receitaMediaAnual: receitaMediaAnual ?? this.receitaMediaAnual,
    ltvMin: ltvMin ?? this.ltvMin,
    ltvMax: ltvMax ?? this.ltvMax,
    ltvEstimado: ltvEstimado ?? this.ltvEstimado,
    tickets: tickets ?? this.tickets,
    ticketMedioAov: ticketMedioAov ?? this.ticketMedioAov,
    facilidadeEncontrar: facilidadeEncontrar ?? this.facilidadeEncontrar,
    facilidadeReunioes: facilidadeReunioes ?? this.facilidadeReunioes,
    potencialEconomico: potencialEconomico ?? this.potencialEconomico,
  );

  Map<String, dynamic> toJson() => {
    'cidade_foco': cidadeFoco.trim(),
    'num_empresas_min': numEmpresasMin.trim(),
    'num_empresas_max': numEmpresasMax.trim(),
    'num_empresas': numEmpresas.trim(),
    'crescimento_min': crescimentoMin.trim(),
    'crescimento_max': crescimentoMax.trim(),
    'crescimento_mercado': crescimentoMercado.trim(),
    'capacidade_min': capacidadeMin.trim(),
    'capacidade_max': capacidadeMax.trim(),
    'capacidade_maxima': capacidadeMaxima.trim(),
    'receita_min': receitaMin.trim(),
    'receita_max': receitaMax.trim(),
    'receita_media_anual': receitaMediaAnual.trim(),
    'ltv_min': ltvMin.trim(),
    'ltv_max': ltvMax.trim(),
    'ltv_estimado': ltvEstimado.trim(),
    'tickets': tickets.map((t) => t.toJson()).toList(),
    'ticket_medio_aov': ticketMedioAov.trim(),
    'facilidade_encontrar': facilidadeEncontrar.trim(),
    'facilidade_reunioes': facilidadeReunioes.trim(),
    'potencial_economico': potencialEconomico.trim(),
  };

  factory MarketNicheMarketData.fromJson(Map<dynamic, dynamic>? json) {
    if (json == null) return const MarketNicheMarketData();

    // Tickets parsing
    final parsedTickets = <MarketTicketItem>[];
    if (json['tickets'] is List) {
      for (final item in (json['tickets'] as List)) {
        if (item is Map) {
          parsedTickets.add(MarketTicketItem.fromJson(item));
        }
      }
    }

    // N° de negócios Min/Max fallback parsing
    String numMin = '${json['num_empresas_min'] ?? json['numEmpresasMin'] ?? ''}'.trim();
    String numMax = '${json['num_empresas_max'] ?? json['numEmpresasMax'] ?? ''}'.trim();
    final rawNum = '${json['num_empresas'] ?? json['numEmpresas'] ?? ''}'.trim();
    if (numMin.isEmpty && numMax.isEmpty && rawNum.isNotEmpty) {
      if (rawNum.contains(' a ')) {
        final p = rawNum.split(' a ');
        numMin = p[0].replaceAll(RegExp(r'[^0-9]'), '');
        numMax = p[1].replaceAll(RegExp(r'[^0-9]'), '');
      } else if (rawNum.contains('-')) {
        final p = rawNum.split('-');
        numMin = p[0].replaceAll(RegExp(r'[^0-9]'), '');
        numMax = p[1].replaceAll(RegExp(r'[^0-9]'), '');
      } else {
        numMin = rawNum.replaceAll(RegExp(r'[^0-9]'), '');
      }
    }

    // Crescimento Min/Max fallback parsing
    String crescMin = '${json['crescimento_min'] ?? json['crescimentoMin'] ?? ''}'.trim();
    String crescMax = '${json['crescimento_max'] ?? json['crescimentoMax'] ?? ''}'.trim();
    final rawCresc = '${json['crescimento_mercado'] ?? json['crescimentoMercado'] ?? ''}'.trim();
    if (crescMin.isEmpty && crescMax.isEmpty && rawCresc.isNotEmpty) {
      if (rawCresc.contains(' a ')) {
        final p = rawCresc.split(' a ');
        crescMin = p[0].replaceAll(RegExp(r'[^0-9.,]'), '');
        crescMax = p[1].replaceAll(RegExp(r'[^0-9.,]'), '');
      } else if (rawCresc.contains('-')) {
        final p = rawCresc.split('-');
        crescMin = p[0].replaceAll(RegExp(r'[^0-9.,]'), '');
        crescMax = p[1].replaceAll(RegExp(r'[^0-9.,]'), '');
      } else {
        crescMin = rawCresc.replaceAll(RegExp(r'[^0-9.,]'), '');
      }
    }

    // Capacidade Min/Max fallback parsing
    String capMin = '${json['capacidade_min'] ?? json['capacidadeMin'] ?? ''}'.trim();
    String capMax = '${json['capacidade_max'] ?? json['capacidadeMax'] ?? ''}'.trim();
    final rawCap = '${json['capacidade_maxima'] ?? json['capacidadeMaxima'] ?? ''}'.trim();
    if (capMin.isEmpty && capMax.isEmpty && rawCap.isNotEmpty) {
      if (rawCap.contains(' a ')) {
        final p = rawCap.split(' a ');
        capMin = p[0].replaceAll(RegExp(r'[^0-9]'), '');
        capMax = p[1].replaceAll(RegExp(r'[^0-9]'), '');
      } else if (rawCap.contains('-')) {
        final p = rawCap.split('-');
        capMin = p[0].replaceAll(RegExp(r'[^0-9]'), '');
        capMax = p[1].replaceAll(RegExp(r'[^0-9]'), '');
      } else {
        capMin = rawCap.replaceAll(RegExp(r'[^0-9]'), '');
      }
    }

    // Receita Min/Max fallback parsing
    String recMin = '${json['receita_min'] ?? json['receitaMin'] ?? ''}'.trim();
    String recMax = '${json['receita_max'] ?? json['receitaMax'] ?? ''}'.trim();
    final rawRec =
        '${json['receita_media_anual'] ?? json['receitaMediaAnual'] ?? ''}'.trim();
    if (recMin.isEmpty && recMax.isEmpty && rawRec.isNotEmpty) {
      if (rawRec.contains(' a ')) {
        final p = rawRec.split(' a ');
        recMin = p[0].replaceAll(RegExp(r'[^0-9]'), '');
        recMax = p[1].replaceAll(RegExp(r'[^0-9]'), '');
      } else if (rawRec.contains('-')) {
        final p = rawRec.split('-');
        recMin = p[0].replaceAll(RegExp(r'[^0-9]'), '');
        recMax = p[1].replaceAll(RegExp(r'[^0-9]'), '');
      } else {
        recMin = rawRec.replaceAll(RegExp(r'[^0-9]'), '');
      }
    }

    // LTV Min/Max fallback parsing
    String ltvMinVal = '${json['ltv_min'] ?? json['ltvMin'] ?? ''}'.trim();
    String ltvMaxVal = '${json['ltv_max'] ?? json['ltvMax'] ?? ''}'.trim();
    final rawLtv =
        '${json['ltv_estimado'] ?? json['ltvEstimado'] ?? ''}'.trim();
    if (ltvMinVal.isEmpty && ltvMaxVal.isEmpty && rawLtv.isNotEmpty) {
      if (rawLtv.contains(' a ')) {
        final p = rawLtv.split(' a ');
        ltvMinVal = p[0].replaceAll(RegExp(r'[^0-9]'), '');
        ltvMaxVal = p[1].replaceAll(RegExp(r'[^0-9]'), '');
      } else if (rawLtv.contains('-')) {
        final p = rawLtv.split('-');
        ltvMinVal = p[0].replaceAll(RegExp(r'[^0-9]'), '');
        ltvMaxVal = p[1].replaceAll(RegExp(r'[^0-9]'), '');
      } else {
        ltvMinVal = rawLtv.replaceAll(RegExp(r'[^0-9]'), '');
      }
    }

    final rawTicket =
        '${json['ticket_medio_aov'] ?? json['ticketMedioAov'] ?? ''}'.trim();

    return MarketNicheMarketData(
      cidadeFoco:
          '${json['cidade_foco'] ?? json['cidadeFoco'] ?? json['cidade'] ?? ''}'.trim(),
      numEmpresasMin: formatThousandsPtBr(numMin),
      numEmpresasMax: formatThousandsPtBr(numMax),
      numEmpresas: rawNum,
      crescimentoMin: crescMin,
      crescimentoMax: crescMax,
      crescimentoMercado: rawCresc,
      capacidadeMin: formatThousandsPtBr(capMin),
      capacidadeMax: formatThousandsPtBr(capMax),
      capacidadeMaxima: rawCap,
      receitaMin: formatThousandsPtBr(recMin),
      receitaMax: formatThousandsPtBr(recMax),
      receitaMediaAnual: rawRec,
      ltvMin: formatThousandsPtBr(ltvMinVal),
      ltvMax: formatThousandsPtBr(ltvMaxVal),
      ltvEstimado: rawLtv,
      tickets: parsedTickets,
      ticketMedioAov: rawTicket,
      facilidadeEncontrar:
          '${json['facilidade_encontrar'] ?? json['facilidadeEncontrar'] ?? ''}'.trim(),
      facilidadeReunioes:
          '${json['facilidade_reunioes'] ?? json['facilidadeReunioes'] ?? ''}'.trim(),
      potencialEconomico:
          '${json['potencial_economico'] ?? json['potencialEconomico'] ?? ''}'.trim(),
    );
  }
}

/// Seção Money Gap de um Nicho (Mapeamento de vazamento financeiro e atrito operacional).
class MarketNicheMoneyGap {
  final String ondeDinheiroPerdido;
  final String comoGeramClientesHoje;
  final String ondePerdaOportunidade;
  final String oQueDependeManual;
  final String ondeLeadsReceitaEscapam;
  final String problemaApareceRepetidamente;
  final String problemaMaisCaro;

  const MarketNicheMoneyGap({
    this.ondeDinheiroPerdido = '',
    this.comoGeramClientesHoje = '',
    this.ondePerdaOportunidade = '',
    this.oQueDependeManual = '',
    this.ondeLeadsReceitaEscapam = '',
    this.problemaApareceRepetidamente = '',
    this.problemaMaisCaro = '',
  });

  bool get hasContent =>
      ondeDinheiroPerdido.isNotEmpty ||
      comoGeramClientesHoje.isNotEmpty ||
      ondePerdaOportunidade.isNotEmpty ||
      oQueDependeManual.isNotEmpty ||
      ondeLeadsReceitaEscapam.isNotEmpty ||
      problemaApareceRepetidamente.isNotEmpty ||
      problemaMaisCaro.isNotEmpty;

  MarketNicheMoneyGap copyWith({
    String? ondeDinheiroPerdido,
    String? comoGeramClientesHoje,
    String? ondePerdaOportunidade,
    String? oQueDependeManual,
    String? ondeLeadsReceitaEscapam,
    String? problemaApareceRepetidamente,
    String? problemaMaisCaro,
  }) => MarketNicheMoneyGap(
    ondeDinheiroPerdido: ondeDinheiroPerdido ?? this.ondeDinheiroPerdido,
    comoGeramClientesHoje: comoGeramClientesHoje ?? this.comoGeramClientesHoje,
    ondePerdaOportunidade: ondePerdaOportunidade ?? this.ondePerdaOportunidade,
    oQueDependeManual: oQueDependeManual ?? this.oQueDependeManual,
    ondeLeadsReceitaEscapam:
        ondeLeadsReceitaEscapam ?? this.ondeLeadsReceitaEscapam,
    problemaApareceRepetidamente:
        problemaApareceRepetidamente ?? this.problemaApareceRepetidamente,
    problemaMaisCaro: problemaMaisCaro ?? this.problemaMaisCaro,
  );

  Map<String, dynamic> toJson() => {
    'onde_dinheiro_perdido': ondeDinheiroPerdido.trim(),
    'como_geram_clientes_hoje': comoGeramClientesHoje.trim(),
    'onde_perda_oportunidade': ondePerdaOportunidade.trim(),
    'o_que_depende_manual': oQueDependeManual.trim(),
    'onde_leads_receita_escapam': ondeLeadsReceitaEscapam.trim(),
    'problema_aparece_repetidamente': problemaApareceRepetidamente.trim(),
    'problema_mais_caro': problemaMaisCaro.trim(),
  };

  factory MarketNicheMoneyGap.fromJson(Map<dynamic, dynamic>? json) {
    if (json == null) return const MarketNicheMoneyGap();
    return MarketNicheMoneyGap(
      ondeDinheiroPerdido:
          '${json['onde_dinheiro_perdido'] ?? json['ondeDinheiroPerdido'] ?? ''}'
              .trim(),
      comoGeramClientesHoje:
          '${json['como_geram_clientes_hoje'] ?? json['comoGeramClientesHoje'] ?? ''}'
              .trim(),
      ondePerdaOportunidade:
          '${json['onde_perda_oportunidade'] ?? json['ondePerdaOportunidade'] ?? ''}'
              .trim(),
      oQueDependeManual:
          '${json['o_que_depende_manual'] ?? json['oQueDependeManual'] ?? ''}'
              .trim(),
      ondeLeadsReceitaEscapam:
          '${json['onde_leads_receita_escapam'] ?? json['ondeLeadsReceitaEscapam'] ?? ''}'
              .trim(),
      problemaApareceRepetidamente:
          '${json['problema_aparece_repetidamente'] ?? json['problemaApareceRepetidamente'] ?? ''}'
              .trim(),
      problemaMaisCaro:
          '${json['problema_mais_caro'] ?? json['problemaMaisCaro'] ?? ''}'
              .trim(),
    );
  }
}

/// Critérios do Niche Score com peso maior que 1.
const kNicheScoreWeights = <String, int>{
  'capacidade_financeira': 2,
  'potencial_recorrencia': 2,
};

/// Avaliação de Niche Score com 10 critérios de 1 a 5 para visualização em Radar Chart.
class MarketNicheScore {
  final int mercadoGrande;
  final int mercadoCrescendo;
  final int capacidadeFinanceira;
  final int dorFrequente;
  final int dorRelevante;
  final int facilEncontrar;
  final int facilReunioes;
  final int valorMensuravel;
  final int iaFechaGap;
  final int potencialRecorrencia;

  const MarketNicheScore({
    this.mercadoGrande = 0,
    this.mercadoCrescendo = 0,
    this.capacidadeFinanceira = 0,
    this.dorFrequente = 0,
    this.dorRelevante = 0,
    this.facilEncontrar = 0,
    this.facilReunioes = 0,
    this.valorMensuravel = 0,
    this.iaFechaGap = 0,
    this.potencialRecorrencia = 0,
  });

  /// Nota de 0 a 50. Capacidade financeira e recorrência contam em dobro: sem caixa
  /// e sem assinatura o nicho não sustenta o negócio.
  int get totalScore {
    var sum = 0;
    var max = 0;
    for (final e in toJson().entries) {
      final weight = kNicheScoreWeights[e.key] ?? 1;
      sum += (e.value as int).clamp(0, 5) * weight;
      max += 5 * weight;
    }
    return (sum * 50 / max).round();
  }

  int get evaluatedCount {
    int c = 0;
    if (mercadoGrande > 0) c++;
    if (mercadoCrescendo > 0) c++;
    if (capacidadeFinanceira > 0) c++;
    if (dorFrequente > 0) c++;
    if (dorRelevante > 0) c++;
    if (facilEncontrar > 0) c++;
    if (facilReunioes > 0) c++;
    if (valorMensuravel > 0) c++;
    if (iaFechaGap > 0) c++;
    if (potencialRecorrencia > 0) c++;
    return c;
  }

  int get maxScore => 50;
  bool get hasContent => evaluatedCount > 0;

  MarketNicheScore copyWith({
    int? mercadoGrande,
    int? mercadoCrescendo,
    int? capacidadeFinanceira,
    int? dorFrequente,
    int? dorRelevante,
    int? facilEncontrar,
    int? facilReunioes,
    int? valorMensuravel,
    int? iaFechaGap,
    int? potencialRecorrencia,
  }) => MarketNicheScore(
    mercadoGrande: mercadoGrande ?? this.mercadoGrande,
    mercadoCrescendo: mercadoCrescendo ?? this.mercadoCrescendo,
    capacidadeFinanceira: capacidadeFinanceira ?? this.capacidadeFinanceira,
    dorFrequente: dorFrequente ?? this.dorFrequente,
    dorRelevante: dorRelevante ?? this.dorRelevante,
    facilEncontrar: facilEncontrar ?? this.facilEncontrar,
    facilReunioes: facilReunioes ?? this.facilReunioes,
    valorMensuravel: valorMensuravel ?? this.valorMensuravel,
    iaFechaGap: iaFechaGap ?? this.iaFechaGap,
    potencialRecorrencia: potencialRecorrencia ?? this.potencialRecorrencia,
  );

  Map<String, dynamic> toJson() => {
    'mercado_grande': mercadoGrande,
    'mercado_crescendo': mercadoCrescendo,
    'capacidade_financeira': capacidadeFinanceira,
    'dor_frequente': dorFrequente,
    'dor_relevante': dorRelevante,
    'facil_encontrar': facilEncontrar,
    'facil_reunioes': facilReunioes,
    'valor_mensuravel': valorMensuravel,
    'ia_fecha_gap': iaFechaGap,
    'potencial_recorrencia': potencialRecorrencia,
  };

  factory MarketNicheScore.fromJson(Map<dynamic, dynamic>? json) {
    if (json == null) return const MarketNicheScore();
    int parseScore(dynamic val) {
      if (val is num) return val.toInt().clamp(0, 5);
      final s = int.tryParse('$val');
      return (s ?? 0).clamp(0, 5);
    }

    return MarketNicheScore(
      mercadoGrande: parseScore(json['mercado_grande'] ?? json['mercadoGrande']),
      mercadoCrescendo:
          parseScore(json['mercado_crescendo'] ?? json['mercadoCrescendo']),
      capacidadeFinanceira: parseScore(
        json['capacidade_financeira'] ?? json['capacidadeFinanceira'],
      ),
      dorFrequente: parseScore(json['dor_frequente'] ?? json['dorFrequente']),
      dorRelevante: parseScore(json['dor_relevante'] ?? json['dorRelevante']),
      facilEncontrar:
          parseScore(json['facil_encontrar'] ?? json['facilEncontrar']),
      facilReunioes:
          parseScore(json['facil_reunioes'] ?? json['facilReunioes']),
      valorMensuravel:
          parseScore(json['valor_mensuravel'] ?? json['valorMensuravel']),
      iaFechaGap: parseScore(json['ia_fecha_gap'] ?? json['iaFechaGap']),
      potencialRecorrencia: parseScore(
        json['potencial_recorrencia'] ?? json['potencialRecorrencia'],
      ),
    );
  }
}

/// Chaves dos campos da aba Gap Analysis, agrupadas pelas seções A–D.
const kGapProblemKeys = <String>[
  'problem_attack',
  'problem_moment',
  'problem_loss',
  'problem_market_today',
  'problem_insufficient',
];
const kGapOldWayKeys = <String>[
  'old_method',
  'old_inefficiency',
  'old_financial_impact',
];
const kGapChainKeys = <String>['chain_first', 'chain_second', 'chain_third'];
const kGapProofKeys = <String>['proof_data', 'proof_case', 'proof_evidence'];

/// Aba Gap Analysis: A · Problema Nº 1, B · The Old Way, C · Consequence Chain, D · Prova.
class MarketNicheGapAnalysis {
  final Map<String, String> values;

  const MarketNicheGapAnalysis([this.values = const {}]);

  String operator [](String key) => values[key] ?? '';

  bool get hasContent => values.values.any((v) => v.trim().isNotEmpty);

  MarketNicheGapAnalysis withValue(String key, String value) =>
      MarketNicheGapAnalysis({...values, key: value});

  Map<String, dynamic> toJson() => {
    for (final e in values.entries)
      if (e.value.trim().isNotEmpty) e.key: e.value.trim(),
  };

  factory MarketNicheGapAnalysis.fromJson(Map<dynamic, dynamic>? json) {
    if (json == null) return const MarketNicheGapAnalysis();
    return MarketNicheGapAnalysis({
      for (final key in [
        ...kGapProblemKeys,
        ...kGapOldWayKeys,
        ...kGapChainKeys,
        ...kGapProofKeys,
      ])
        if ('${json[key] ?? ''}'.trim().isNotEmpty) key: '${json[key]}'.trim(),
    });
  }
}

const kCostCategories = <String>[
  'Equipe',
  'Aluguel / estrutura',
  'Equipamentos',
  'Marketing',
  'Outros',
];

/// Item de custo do nicho. [recurrence] é `mensal` ou `unico`.
class MarketCostItem {
  final String id;
  final String category;
  final String name;
  final double amount;
  final String recurrence;

  const MarketCostItem({
    required this.id,
    required this.category,
    required this.name,
    required this.amount,
    this.recurrence = 'mensal',
  });

  bool get isMonthly => recurrence != 'unico';

  Map<String, dynamic> toJson() => {
    'id': id,
    'category': category,
    'name': name.trim(),
    'amount': amount,
    'recurrence': recurrence,
  };

  factory MarketCostItem.fromJson(Map<dynamic, dynamic> json) => MarketCostItem(
    id: '${json['id'] ?? DateTime.now().microsecondsSinceEpoch}',
    category: '${json['category'] ?? 'Outros'}'.trim(),
    name: '${json['name'] ?? ''}'.trim(),
    amount: json['amount'] is num
        ? (json['amount'] as num).toDouble()
        : double.tryParse('${json['amount'] ?? ''}') ?? 0,
    recurrence: '${json['recurrence'] ?? 'mensal'}' == 'unico'
        ? 'unico'
        : 'mensal',
  );
}

/// Aba Custos: custos do nicho por categoria, com total mensal, pontual e geral.
class MarketNicheCosts {
  final List<MarketCostItem> items;

  const MarketNicheCosts([this.items = const []]);

  bool get hasContent => items.isNotEmpty;

  double get totalMonthly =>
      items.where((e) => e.isMonthly).fold(0.0, (a, e) => a + e.amount);

  double get totalOneTime =>
      items.where((e) => !e.isMonthly).fold(0.0, (a, e) => a + e.amount);

  double get total => totalMonthly + totalOneTime;

  double totalOf(String category) => items
      .where((e) => e.category == category)
      .fold(0.0, (a, e) => a + e.amount);

  List<Map<String, dynamic>> toJson() => items.map((e) => e.toJson()).toList();

  factory MarketNicheCosts.fromJson(dynamic json) {
    if (json is! List) return const MarketNicheCosts();
    return MarketNicheCosts([
      for (final e in json.whereType<Map>()) MarketCostItem.fromJson(e),
    ]);
  }
}

/// Uma dor do atendimento ao lead, na tela de Dores.
class MarketPainItem {
  final String title;
  final String moment;
  final String today;
  final String loss;

  const MarketPainItem({this.title = '', this.moment = '', this.today = '', this.loss = ''});

  bool get isEmpty => title.isEmpty && moment.isEmpty && today.isEmpty && loss.isEmpty;

  Map<String, dynamic> toJson() => {
    'title': title.trim(),
    'moment': moment.trim(),
    'today': today.trim(),
    'loss': loss.trim(),
  };

  factory MarketPainItem.fromJson(Map<dynamic, dynamic> json) => MarketPainItem(
    title: '${json['title'] ?? ''}'.trim(),
    moment: '${json['moment'] ?? ''}'.trim(),
    today: '${json['today'] ?? ''}'.trim(),
    loss: '${json['loss'] ?? ''}'.trim(),
  );
}

/// Dores do nicho e as premissas da estimativa de perda. Os números da conta
/// ficam em [MarketNicheAccount], para não haver duas contas.
class MarketNichePainMap {
  final List<MarketPainItem> pains;

  /// De onde vem cada número (fonte ou "estimativa").
  final String premises;

  const MarketNichePainMap({this.pains = const [], this.premises = ''});

  bool get hasContent => pains.isNotEmpty;

  Map<String, dynamic> toJson() => {
    'pains': pains.map((e) => e.toJson()).toList(),
    'premises': premises.trim(),
  };

  factory MarketNichePainMap.fromJson(Map<dynamic, dynamic>? json) {
    if (json == null) return const MarketNichePainMap();
    final raw = json['pains'];
    final premises = json['premises'];
    return MarketNichePainMap(
      pains: raw is List
          ? raw.whereType<Map>().map(MarketPainItem.fromJson).where((e) => !e.isEmpty).toList()
          : const [],
      premises: premises is List
          ? premises.map((e) => '$e'.trim()).where((e) => e.isNotEmpty).join('\n')
          : '${premises ?? ''}'.trim(),
    );
  }
}

/// Entidade completa de um Nicho dentro de um Mercado.
class MarketNiche {
  final String id;
  final String name;
  final String description;
  final MarketNicheOpportunity opportunity;
  final MarketNicheSolution solution;
  final MarketNicheAccount account;
  final MarketNicheMarketData marketData;
  final MarketNicheMoneyGap moneyGap;
  final MarketNicheScore score;
  final String whyMarket;
  final String whyNow;
  final List<String> personaIds;
  final List<String> infrastructureIds;
  final MarketNicheGapAnalysis gapAnalysis;
  final MarketNicheCosts costs;
  final MarketNichePainMap painMap;
  final String status; // 'ativo' | 'foco' | 'arquivado'
  final String? lastMappedAt;
  final bool conhecoAlguem;

  bool get isEmFoco => status == 'foco';
  bool get isArquivado => status == 'arquivado';

  String get lastMappedLabel {
    if (lastMappedAt == null || lastMappedAt!.trim().isEmpty) return 'Não mapeado';
    final dt = DateTime.tryParse(lastMappedAt!);
    if (dt == null) return lastMappedAt!;
    final local = dt.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year} '
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  const MarketNiche({
    required this.id,
    required this.name,
    this.description = '',
    this.opportunity = const MarketNicheOpportunity(),
    this.solution = const MarketNicheSolution(),
    this.account = const MarketNicheAccount(),
    this.marketData = const MarketNicheMarketData(),
    this.moneyGap = const MarketNicheMoneyGap(),
    this.score = const MarketNicheScore(),
    this.whyMarket = '',
    this.whyNow = '',
    this.personaIds = const [],
    this.infrastructureIds = const [],
    this.gapAnalysis = const MarketNicheGapAnalysis(),
    this.costs = const MarketNicheCosts(),
    this.painMap = const MarketNichePainMap(),
    this.status = 'ativo',
    this.lastMappedAt,
    this.conhecoAlguem = false,
  });

  MarketNiche copyWith({
    String? id,
    String? name,
    String? description,
    MarketNicheOpportunity? opportunity,
    MarketNicheSolution? solution,
    MarketNicheAccount? account,
    MarketNicheMarketData? marketData,
    MarketNicheMoneyGap? moneyGap,
    MarketNicheScore? score,
    String? whyMarket,
    String? whyNow,
    List<String>? personaIds,
    List<String>? infrastructureIds,
    MarketNicheGapAnalysis? gapAnalysis,
    MarketNicheCosts? costs,
    MarketNichePainMap? painMap,
    String? status,
    String? lastMappedAt,
    bool clearLastMappedAt = false,
    bool? conhecoAlguem,
  }) => MarketNiche(
    id: id ?? this.id,
    name: name ?? this.name,
    description: description ?? this.description,
    opportunity: opportunity ?? this.opportunity,
    solution: solution ?? this.solution,
    account: account ?? this.account,
    marketData: marketData ?? this.marketData,
    moneyGap: moneyGap ?? this.moneyGap,
    score: score ?? this.score,
    whyMarket: whyMarket ?? this.whyMarket,
    whyNow: whyNow ?? this.whyNow,
    personaIds: personaIds ?? this.personaIds,
    infrastructureIds: infrastructureIds ?? this.infrastructureIds,
    gapAnalysis: gapAnalysis ?? this.gapAnalysis,
    costs: costs ?? this.costs,
    painMap: painMap ?? this.painMap,
    status: status ?? this.status,
    lastMappedAt: clearLastMappedAt ? null : (lastMappedAt ?? this.lastMappedAt),
    conhecoAlguem: conhecoAlguem ?? this.conhecoAlguem,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name.trim(),
    'description': description.trim(),
    'opportunity': opportunity.toJson(),
    'solution': solution.toJson(),
    'account': account.toJson(),
    'market_data': marketData.toJson(),
    'money_gap': moneyGap.toJson(),
    'score': score.toJson(),
    'why_market': whyMarket.trim(),
    'why_now': whyNow.trim(),
    'persona_ids': personaIds,
    'infrastructure_ids': infrastructureIds,
    'gap_analysis': gapAnalysis.toJson(),
    'costs': costs.toJson(),
    'pain_map': painMap.toJson(),
    'status': status,
    'conheco_alguem': conhecoAlguem,
    if (lastMappedAt != null) 'last_mapped_at': lastMappedAt,
  };

  factory MarketNiche.fromJson(Map<dynamic, dynamic> json, [int index = 0]) {
    final name = '${json['name'] ?? ''}'.trim();
    final rawStatus = '${json['status'] ?? 'ativo'}'.trim();
    return MarketNiche(
      id: '${json['id'] ?? 'niche_$index'}'.trim(),
      name: name,
      status: rawStatus.isEmpty ? 'ativo' : rawStatus,
      conhecoAlguem: json['conheco_alguem'] == true || json['conhecoAlguem'] == true,
      lastMappedAt: (json['last_mapped_at'] as String?)?.trim().isNotEmpty == true
          ? (json['last_mapped_at'] as String).trim()
          : null,
      description: '${json['description'] ?? ''}'.trim(),
      opportunity: json['opportunity'] is Map
          ? MarketNicheOpportunity.fromJson(json['opportunity'] as Map)
          : const MarketNicheOpportunity(),
      solution: json['solution'] is Map
          ? MarketNicheSolution.fromJson(json['solution'] as Map)
          : const MarketNicheSolution(),
      account: json['account'] is Map
          ? MarketNicheAccount.fromJson(json['account'] as Map)
          : const MarketNicheAccount(),
      marketData: json['market_data'] is Map
          ? MarketNicheMarketData.fromJson(json['market_data'] as Map)
          : const MarketNicheMarketData(),
      moneyGap: json['money_gap'] is Map
          ? MarketNicheMoneyGap.fromJson(json['money_gap'] as Map)
          : const MarketNicheMoneyGap(),
      score: json['score'] is Map
          ? MarketNicheScore.fromJson(json['score'] as Map)
          : const MarketNicheScore(),
      whyMarket: '${json['why_market'] ?? ''}'.trim(),
      whyNow: '${json['why_now'] ?? ''}'.trim(),
      personaIds: json['persona_ids'] is List
          ? [
              for (final e in json['persona_ids'] as List)
                if ('$e'.trim().isNotEmpty) '$e'.trim(),
            ]
          : const [],
      infrastructureIds: json['infrastructure_ids'] is List
          ? [
              for (final e in json['infrastructure_ids'] as List)
                if ('$e'.trim().isNotEmpty) '$e'.trim(),
            ]
          : const [],
      gapAnalysis: json['gap_analysis'] is Map
          ? MarketNicheGapAnalysis.fromJson(json['gap_analysis'] as Map)
          : const MarketNicheGapAnalysis(),
      costs: MarketNicheCosts.fromJson(json['costs']),
      painMap: json['pain_map'] is Map
          ? MarketNichePainMap.fromJson(json['pain_map'] as Map)
          : const MarketNichePainMap(),
    );
  }

  /// Cria um novo Nicho totalmente limpo (vazio), sem dados pré-preenchidos.
  factory MarketNiche.createDefault({
    required String name,
    String description = '',
  }) => MarketNiche(
    id: 'niche_${DateTime.now().microsecondsSinceEpoch}',
    name: name.trim(),
    description: description.trim(),
    opportunity: const MarketNicheOpportunity(),
    solution: const MarketNicheSolution(),
    account: const MarketNicheAccount(),
    marketData: const MarketNicheMarketData(),
    moneyGap: const MarketNicheMoneyGap(),
    score: const MarketNicheScore(),
    infrastructureIds: const [],
  );
}

/// Agregador tipado de Contexto do Setor, Cadeia de Valor (Atrai..Fideliza) e Nichos de um Mercado.
class MarketStructuredData {
  final List<MarketSectorStat> sectorContext;
  final List<MarketValueChainStage> valueChain;
  final List<MarketNiche> niches;
  final int? explicitNicheCount;

  const MarketStructuredData({
    required this.sectorContext,
    required this.valueChain,
    required this.niches,
    this.explicitNicheCount,
  });

  int get nicheCount => explicitNicheCount ?? niches.length;

  MarketStructuredData copyWith({
    List<MarketSectorStat>? sectorContext,
    List<MarketValueChainStage>? valueChain,
    List<MarketNiche>? niches,
    int? explicitNicheCount,
  }) => MarketStructuredData(
    sectorContext: sectorContext ?? this.sectorContext,
    valueChain: valueChain ?? this.valueChain,
    niches: niches ?? this.niches,
    explicitNicheCount: explicitNicheCount ?? this.explicitNicheCount,
  );

  static List<MarketSectorStat> parseSectorStats(dynamic rawSector) {
    if (rawSector is String && rawSector.trim().startsWith('[')) {
      try {
        final decoded = jsonDecode(rawSector);
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map(MarketSectorStat.fromJson)
              .where((s) => s.value.isNotEmpty || s.label.isNotEmpty)
              .toList();
        }
      } catch (_) {}
    } else if (rawSector is List) {
      return rawSector
          .whereType<Map>()
          .map(MarketSectorStat.fromJson)
          .where((s) => s.value.isNotEmpty || s.label.isNotEmpty)
          .toList();
    }
    return const [];
  }

  static int countNiches(Map<dynamic, dynamic> details) {
    final rawNichesJson = details['niches_json'];
    if (rawNichesJson is String && rawNichesJson.trim().startsWith('[')) {
      try {
        final decoded = jsonDecode(rawNichesJson);
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .where((m) => '${m['name'] ?? ''}'.trim().isNotEmpty)
              .length;
        }
      } catch (_) {}
    } else if (rawNichesJson is List) {
      return rawNichesJson
          .whereType<Map>()
          .where((m) => '${m['name'] ?? ''}'.trim().isNotEmpty)
          .length;
    }
    final legacyNiches = '${details['niches'] ?? ''}'.trim();
    if (legacyNiches.isNotEmpty) {
      return legacyNiches
          .split(RegExp(r'[,;\n]+'))
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .length;
    }
    return 0;
  }

  factory MarketStructuredData.fromDetails(
    Map<dynamic, dynamic> details, {
    bool skipNiches = false,
    int? explicitNicheCount,
  }) {
    // 1. Parse Sector Context
    final sectorStats = parseSectorStats(details['sector_context_json']);

    // 2. Parse Value Chain (Atrai, Captura, Converte, Entrega, Fideliza)
    List<String> cleanStageItems(List<dynamic> rawList) => rawList
        .map((e) => '$e'.trim().replaceFirst(RegExp(r'^\+\s*'), ''))
        .where((e) => e.isNotEmpty)
        .toList();

    Map<String, List<String>> stageMap = {};
    final rawChain = details['value_chain_json'];
    if (rawChain is String && rawChain.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawChain);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            final v = entry.value;
            if (v is List) {
              stageMap['${entry.key}'] = cleanStageItems(v);
            }
          }
        } else if (decoded is List) {
          for (final item in decoded.whereType<Map>()) {
            final key = '${item['key'] ?? ''}'.trim();
            final list = item['items'];
            if (key.isNotEmpty && list is List) {
              stageMap[key] = cleanStageItems(list);
            }
          }
        }
      } catch (_) {}
    }
    final stages = kDefaultValueChainStages.map((def) {
      if (stageMap.containsKey(def.key)) {
        return def.copyWith(items: stageMap[def.key]!);
      }
      return def;
    }).toList();

    // 3. Parse Niches (otimizado: se skipNiches for true, pula decodificação pesada)
    List<MarketNiche> nichesList = [];
    int? calculatedNicheCount;

    if (skipNiches) {
      calculatedNicheCount = explicitNicheCount ?? countNiches(details);
    } else {
      final rawNichesJson = details['niches_json'];
      if (rawNichesJson is String && rawNichesJson.trim().startsWith('[')) {
        try {
          final decoded = jsonDecode(rawNichesJson);
          if (decoded is List) {
            int idx = 0;
            for (final item in decoded.whereType<Map>()) {
              final n = MarketNiche.fromJson(item, idx++);
              if (n.name.isNotEmpty) nichesList.add(n);
            }
          }
        } catch (_) {}
      } else if (rawNichesJson is List) {
        int idx = 0;
        for (final item in rawNichesJson.whereType<Map>()) {
          final n = MarketNiche.fromJson(item, idx++);
          if (n.name.isNotEmpty) nichesList.add(n);
        }
      } else {
        // Fallback: se havia nichos legados separados por vírgula em details['niches']
        final legacyNiches = '${details['niches'] ?? ''}'.trim();
        if (legacyNiches.isNotEmpty) {
          final names = legacyNiches
              .split(RegExp(r'[,;\n]+'))
              .map((s) => s.trim())
              .where((s) => s.isNotEmpty)
              .toList();
          for (int i = 0; i < names.length; i++) {
            nichesList.add(
              MarketNiche(
                id: 'legacy_niche_$i',
                name: names[i],
                opportunity: MarketNicheOpportunity.defaults(names[i]),
                solution: MarketNicheSolution.defaults(),
                account: const MarketNicheAccount(),
              ),
            );
          }
        }
      }
    }

    return MarketStructuredData(
      sectorContext: sectorStats,
      valueChain: stages,
      niches: nichesList,
      explicitNicheCount: calculatedNicheCount,
    );
  }

  Map<String, String> toDetailsFields() => {
    'sector_context_json': jsonEncode(sectorContext.map((e) => e.toJson()).toList()),
    'value_chain_json': jsonEncode({
      for (final stage in valueChain) stage.key: stage.items,
    }),
    'niches_json': jsonEncode(niches.map((e) => e.toJson()).toList()),
    'niches': niches.map((e) => e.name).join(', '),
  };
}

const marketFieldLabels = {
  'name': 'Título do mercado',
  'description': 'Descrição e contexto',
  'tese_mercado': 'Tese 1 · Mercado (Quem já investe)',
  'tese_problema': 'Tese 2 · Problema (O que perdem hoje)',
  'tese_causa': 'Tese 3 · Causa (Causa raiz)',
  'tese_mecanismo': 'Tese 4 · Mecanismo (Infraestrutura/IA)',
  'tese_resultado': 'Tese 5 · Resultado (Ganho direto)',
  'ddra_dor': 'DOR (1 a 5) · O problema incomoda de verdade?',
  'ddra_dinheiro': 'DINHEIRO (1 a 5) · Resolver gera ou economiza caixa?',
  'ddra_repeticao': 'REPETIÇÃO (1 a 5) · Acontece igual em empresas parecidas?',
  'ddra_acesso': 'ACESSO (1 a 5) · Você chega em quem assina o contrato?',
  'urgencia': '1. URGÊNCIA (Dói toda semana?)',
  'poder_compra': '2. PODER DE COMPRA (Tem caixa para setup + SaaS?)',
  'demanda_existente': '3. DEMANDA EXISTENTE (Já gasta tentando resolver?)',
  'acessibilidade': '4. ACESSIBILIDADE (Chega até o decisor?)',
  'onde_dinheiro_perdido': 'Pergunta 1: Onde o dinheiro está sendo perdido?',
  'como_conseguem_cliente': 'Pergunta 2: Como conseguem cliente hoje?',
  'top_player_vs_mediano': 'Pergunta 3: O que o top player faz que o mediano não faz?',
  'ticket_e_fechamento': 'Pergunta 4: Ticket médio e taxa de fechamento',
  'repetibilidade': '5. REPETIBILIDADE (Dá para produtizar?)',
  'niches': 'Nichos e segmentos',
  'audience': 'Público-alvo e decisor',
  'geography': 'Região atendida',
  'pains': 'Dores e necessidades latentes',
  'channels': 'Canais de aquisição e relacionamento',
  'competitors': 'Concorrentes e alternativas',
  'trends': 'Tendências e oportunidades',
  'evidence': 'Fontes e validação',
  'notes': 'Observações estratégicas',
  'sector_context_json': 'Contexto do setor (JSON)',
  'value_chain_json': 'Jornada do mercado (JSON)',
  'niches_json': 'Nichos estruturados (JSON)',
};

final marketRepositoryProvider = Provider(
  (ref) => MarketRepository(ref.watch(convexClientProvider)),
);
final businessMarketsProvider = FutureProvider<CompanyRow>(
  (ref) => ref.watch(marketRepositoryProvider).list(),
);

class MarketRepository {
  final ConvexClient client;
  MarketRepository(this.client);
  Future<CompanyRow> list() async =>
      companyRow(await client.query('alinhamento:listBusinessMarkets', {}));
  Future<void> save(CompanyRow row) async =>
      client.mutation('alinhamento:saveBusinessMarket', row);
  Future<void> link(String marketId, String infraId, bool linked) async =>
      client.mutation('alinhamento:linkBusinessMarket', {
        'market_id': marketId,
        'infrastructure_id': infraId,
        'linked': linked,
      });
  Future<void> remove(CompanyRow row) async => client.mutation(
    'alinhamento:removeBusinessMarket',
    {'id': row['id'], 'revision': row['revision']},
  );
}
