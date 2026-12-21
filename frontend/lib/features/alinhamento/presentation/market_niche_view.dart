import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../data/business_market.dart';
import '../data/company_map.dart';
import 'alinhamento_theme.dart';
import 'niche_gap_cost_views.dart';
import 'niche_score_view.dart';

String formatBrlCurrency(double value) {
  final rounded = value.round();
  final sign = rounded < 0 ? '-' : '';
  final digits = rounded.abs().toString();
  final buffer = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(digits[i]);
  }
  return '${sign}R\$ ${buffer.toString()}';
}

String formatFocusLabel(String rawFocus) {
  final trimmed = rawFocus.trim();
  if (trimmed.isEmpty) return '';
  return trimmed.startsWith('◎') ? trimmed : '◎ $trimmed';
}

/// Abre o Playbook de um Nicho em formato de gaveta lateral deslizante (Slide-Over Drawer à direita),
/// retornando o `MarketNiche` atualizado ao salvar.
Future<MarketNiche?> showMarketNicheEditorModal(
  BuildContext context, {
  MarketNiche? initialNiche,
  int initialTabIndex = 0,
}) {
  final niche = initialNiche ?? MarketNiche.createDefault(name: '');
  return showGeneralDialog<MarketNiche>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Fechar nicho',
    barrierColor: Colors.black.withValues(alpha: 0.65),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (ctx, anim1, anim2) {
      return Align(
        alignment: Alignment.centerRight,
        child: Material(
          color: Colors.transparent,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final panelWidth = constraints.maxWidth > 760
                  ? (constraints.maxWidth * 0.62).clamp(620.0, 860.0)
                  : constraints.maxWidth;
              return SizedBox(
                width: panelWidth,
                height: constraints.maxHeight,
                child: MarketNichePlaybookPanel(
                  key: ValueKey('modal_${niche.id}_$initialTabIndex'),
                  initialNiche: niche,
                  initialTabIndex: initialTabIndex,
                  isNew: initialNiche == null,
                  onClose: () => Navigator.of(ctx).pop(),
                  onSave: (saved) => Navigator.of(ctx).pop(saved),
                ),
              );
            },
          ),
        ),
      );
    },
    transitionBuilder: (ctx, anim, secondaryAnim, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(1.0, 0.0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      );
    },
  );
}

/// Abre o Playbook de um Nicho em gaveta lateral e salva no repositório ao confirmar.
Future<void> openAndSaveMarketNiche(
  BuildContext context,
  WidgetRef ref, {
  required CompanyRow market,
  MarketNiche? existingNiche,
  int? existingIndex,
  int initialTabIndex = 0,
}) async {
  final result = await showMarketNicheEditorModal(
    context,
    initialNiche: existingNiche,
    initialTabIndex: initialTabIndex,
  );
  if (result == null) return;

  final details = companyRow(market['details']);
  final structured = MarketStructuredData.fromDetails(details);
  final updatedNiches = [...structured.niches];
  if (existingIndex != null &&
      existingIndex >= 0 &&
      existingIndex < updatedNiches.length) {
    updatedNiches[existingIndex] = result;
  } else {
    updatedNiches.add(result);
  }

  final nextStructured = structured.copyWith(niches: updatedNiches);
  final nextDetails = <String, dynamic>{
    ...details,
    ...nextStructured.toDetailsFields(),
  };

  final payload = {
    ...market,
    'revision': market['revision'] ?? 0,
    'name': market['name'],
    'details': nextDetails,
    'status': market['status'] ?? 'ativo',
  };

  try {
    await ref.read(marketRepositoryProvider).save(payload);
  } catch (e) {
    try {
      final freshData = await ref.read(marketRepositoryProvider).list();
      final freshMarkets = companyRows(freshData['markets']);
      final found = freshMarkets.where((m) => m['id'] == market['id']).toList();
      if (found.isNotEmpty) {
        final latestRev = (found.first['revision'] as num?)?.toInt() ?? (market['revision'] ?? 0);
        final freshDetails = Map<String, dynamic>.from(found.first['details'] as Map? ?? const {});
        final freshStructured = MarketStructuredData.fromDetails(freshDetails);
        final freshNiches = List<MarketNiche>.from(freshStructured.niches);
        final idx = freshNiches.indexWhere((n) => n.id == result.id);
        if (idx >= 0) {
          freshNiches[idx] = result;
        } else {
          freshNiches.add(result);
        }
        final retryDetails = <String, dynamic>{
          ...freshDetails,
          ...freshStructured.copyWith(niches: freshNiches).toDetailsFields(),
        };
        await ref.read(marketRepositoryProvider).save({
          ...found.first,
          'revision': latestRev,
          'details': retryDetails,
        });
      }
    } catch (_) {}
  }
  ref.invalidate(businessMarketsProvider);
}

/// Painel lateral do Playbook do Nicho (3 Abas: Oportunidade, Solução, A conta).
/// Tudo começa vazio quando é um novo nicho, sem itens pré-adicionados.
class MarketNichePlaybookPanel extends StatefulWidget {
  final MarketNiche initialNiche;
  final int initialTabIndex;
  final bool isNew;
  final VoidCallback onClose;
  final ValueChanged<MarketNiche> onSave;
  final List<MarketNiche>? allNiches;
  final int? activeNicheIndex;
  final ValueChanged<int>? onSelectNicheIndex;
  final VoidCallback? onNewNicheRequested;
  final bool? isFullScreen;
  final VoidCallback? onToggleFullScreen;

  const MarketNichePlaybookPanel({
    super.key,
    required this.initialNiche,
    this.initialTabIndex = 0,
    this.isNew = false,
    required this.onClose,
    required this.onSave,
    this.allNiches,
    this.activeNicheIndex,
    this.onSelectNicheIndex,
    this.onNewNicheRequested,
    this.isFullScreen,
    this.onToggleFullScreen,
  });

  @override
  State<MarketNichePlaybookPanel> createState() =>
      _MarketNichePlaybookPanelState();
}

/// Formata valores numéricos em tempo real adicionando o separador de milhar (ponto: '.') no padrão pt-BR.
/// Ex.: 2000 -> 2.000, 480000 -> 480.000. Preserva a posição do cursor e lida com backspace.
class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) {
      return newValue;
    }
    String digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    final oldOffset = newValue.selection.end;
    int digitsBeforeCursor = newValue.text
        .substring(0, oldOffset.clamp(0, newValue.text.length))
        .replaceAll(RegExp(r'[^0-9]'), '')
        .length;

    // Se o usuário apagou apenas o ponto separador via backspace, remove também o dígito anterior
    if (oldValue.text.length > newValue.text.length) {
      final oldDigits = oldValue.text.replaceAll(RegExp(r'[^0-9]'), '');
      if (digits == oldDigits && digitsBeforeCursor > 0) {
        digits = digits.substring(0, digitsBeforeCursor - 1) +
            digits.substring(digitsBeforeCursor);
        digitsBeforeCursor--;
      }
    }

    final formatted = formatThousandsPtBr(digits);

    int newOffset = 0;
    int digitCount = 0;
    while (newOffset < formatted.length && digitCount < digitsBeforeCursor) {
      if (formatted[newOffset] != '.') {
        digitCount++;
      }
      newOffset++;
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: newOffset.clamp(0, formatted.length)),
    );
  }
}

class _TicketItemControllers {
  final TextEditingController labelCtrl;
  String type; // 'Único', 'Mensal', 'Anual'
  final TextEditingController minCtrl;
  final TextEditingController maxCtrl;

  _TicketItemControllers({
    String label = '',
    String type = 'Único',
    String min = '',
    String max = '',
  })  : labelCtrl = TextEditingController(text: label),
        type = const ['Único', 'Mensal', 'Anual'].contains(type) ? type : 'Único',
        minCtrl = TextEditingController(text: formatThousandsPtBr(min)),
        maxCtrl = TextEditingController(text: formatThousandsPtBr(max));

  void dispose() {
    labelCtrl.dispose();
    minCtrl.dispose();
    maxCtrl.dispose();
  }
}

class _MarketNichePlaybookPanelState extends State<MarketNichePlaybookPanel> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _thesisCtrl;
  late final TextEditingController _whatToSellCtrl;
  late final TextEditingController _startWithCutCtrl;
  late final TextEditingController _trackResultCtrl;
  late final TextEditingController _oppMonthCtrl;
  late final TextEditingController _convImpCtrl;
  late final TextEditingController _marginSaleCtrl;
  late final TextEditingController _implCtrl;
  late final TextEditingController _recCtrl;
  late final List<TextEditingController> _opStepCtrls;

  // Market Data Controllers
  late final TextEditingController _cidadeFocoCtrl;
  late final TextEditingController _numEmpresasMinCtrl;
  late final TextEditingController _numEmpresasMaxCtrl;
  late final TextEditingController _numEmpresasCtrl;
  late final TextEditingController _crescimentoMinCtrl;
  late final TextEditingController _crescimentoMaxCtrl;
  late final TextEditingController _crescimentoMercadoCtrl;
  late final TextEditingController _capacidadeMinCtrl;
  late final TextEditingController _capacidadeMaxCtrl;
  late final TextEditingController _capacidadeMaximaCtrl;
  late final TextEditingController _receitaMinCtrl;
  late final TextEditingController _receitaMaxCtrl;
  late final TextEditingController _receitaMediaAnualCtrl;
  late final TextEditingController _ltvMinCtrl;
  late final TextEditingController _ltvMaxCtrl;
  late final TextEditingController _ltvEstimadoCtrl;
  late final TextEditingController _ticketMedioAovCtrl;
  late final List<_TicketItemControllers> _ticketCtrls;
  late final TextEditingController _facilidadeEncontrarCtrl;
  late final TextEditingController _facilidadeReunioesCtrl;
  late final TextEditingController _potencialEconomicoCtrl;

  // Money Gap Controllers
  late final TextEditingController _ondeDinheiroPerdidoCtrl;
  late final TextEditingController _comoGeramClientesHojeCtrl;
  late final TextEditingController _ondePerdaOportunidadeCtrl;
  late final TextEditingController _oQueDependeManualCtrl;
  late final TextEditingController _ondeLeadsReceitaEscapamCtrl;
  late final TextEditingController _problemaApareceRepetidamenteCtrl;
  late final TextEditingController _problemaMaisCaroCtrl;

  late List<MarketValueLossItem> _valueLosses;
  late List<MarketStakeholderItem> _stakeholders;
  late List<String> _questions;
  late MarketNicheScore _score;
  late final TextEditingController _whyMarketCtrl;
  late final TextEditingController _whyNowCtrl;
  late List<String> _personaIds;
  late List<String> _infrastructureIds;
  late MarketNicheGapAnalysis _gap;
  late MarketNicheCosts _costs;
  String? _lastMappedAt;
  String? _validationError;
  int _selectedTab = 0;
  Timer? _autoSaveTimer;

  void _scheduleAutoSave() {
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      final niche = _buildCurrentNiche();
      widget.onSave(niche);
    });
  }

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTabIndex.clamp(0, 8);
    final n = widget.initialNiche;
    _score = n.score;
    _whyMarketCtrl = TextEditingController(text: n.whyMarket);
    _whyNowCtrl = TextEditingController(text: n.whyNow);
    _personaIds = [...n.personaIds];
    _infrastructureIds = [...n.infrastructureIds];
    _gap = n.gapAnalysis;
    _costs = n.costs;
    _lastMappedAt = n.lastMappedAt;
    _nameCtrl = TextEditingController(text: n.name);
    _descCtrl = TextEditingController(text: n.description);
    _thesisCtrl = TextEditingController(text: n.opportunity.thesis);
    _whatToSellCtrl = TextEditingController(text: n.solution.whatToSell);
    _startWithCutCtrl = TextEditingController(text: n.solution.startWithCut);
    _trackResultCtrl = TextEditingController(text: n.solution.trackResult);

    _oppMonthCtrl = TextEditingController(
      text: n.account.monthlyOpportunities > 0
          ? n.account.monthlyOpportunities.toStringAsFixed(0)
          : '',
    );
    _convImpCtrl = TextEditingController(
      text: n.account.conversionImprovementPercent > 0
          ? (n.account.conversionImprovementPercent % 1 == 0
                ? n.account.conversionImprovementPercent.toStringAsFixed(0)
                : n.account.conversionImprovementPercent.toStringAsFixed(1))
          : '',
    );
    _marginSaleCtrl = TextEditingController(
      text: n.account.contributionMarginPerSale > 0
          ? n.account.contributionMarginPerSale.toStringAsFixed(0)
          : '',
    );
    _implCtrl = TextEditingController(text: n.account.implementationDescription);
    _recCtrl = TextEditingController(text: n.account.recurrenceDescription);

    final steps = n.solution.operationSteps.length == 5
        ? n.solution.operationSteps
        : kEmptyOperationSteps;
    _opStepCtrls = [
      for (final step in steps) TextEditingController(text: step.description),
    ];

    final md = n.marketData;
    _cidadeFocoCtrl = TextEditingController(text: md.cidadeFoco);
    _numEmpresasMinCtrl = TextEditingController(text: formatThousandsPtBr(md.numEmpresasMin));
    _numEmpresasMaxCtrl = TextEditingController(text: formatThousandsPtBr(md.numEmpresasMax));
    _numEmpresasCtrl = TextEditingController(text: md.numEmpresas);
    _crescimentoMinCtrl = TextEditingController(text: md.crescimentoMin);
    _crescimentoMaxCtrl = TextEditingController(text: md.crescimentoMax);
    _crescimentoMercadoCtrl = TextEditingController(text: md.crescimentoMercado);
    _capacidadeMinCtrl = TextEditingController(text: formatThousandsPtBr(md.capacidadeMin));
    _capacidadeMaxCtrl = TextEditingController(text: formatThousandsPtBr(md.capacidadeMax));
    _capacidadeMaximaCtrl = TextEditingController(text: md.capacidadeMaxima);
    _receitaMinCtrl = TextEditingController(text: formatThousandsPtBr(md.receitaMin));
    _receitaMaxCtrl = TextEditingController(text: formatThousandsPtBr(md.receitaMax));
    _receitaMediaAnualCtrl = TextEditingController(text: md.receitaMediaAnual);
    _ltvMinCtrl = TextEditingController(text: formatThousandsPtBr(md.ltvMin));
    _ltvMaxCtrl = TextEditingController(text: formatThousandsPtBr(md.ltvMax));
    _ltvEstimadoCtrl = TextEditingController(text: md.ltvEstimado);
    _ticketMedioAovCtrl = TextEditingController(text: md.ticketMedioAov);

    _ticketCtrls = [];
    if (md.tickets.isNotEmpty) {
      for (final t in md.tickets) {
        _ticketCtrls.add(_TicketItemControllers(
          label: t.label,
          type: t.type,
          min: formatThousandsPtBr(t.min),
          max: formatThousandsPtBr(t.max),
        ));
      }
    } else if (md.ticketMedioAov.isNotEmpty) {
      final lines = md.ticketMedioAov.split('\n');
      for (final line in lines) {
        final trimmed = line.trim();
        if (trimmed.isEmpty) continue;
        String label = '';
        String val = trimmed.replaceAll(r'R$', '').trim();
        String type = 'Único';
        if (trimmed.toLowerCase().contains('mensal')) type = 'Mensal';
        if (trimmed.toLowerCase().contains('anual')) type = 'Anual';
        if (trimmed.contains('(') && trimmed.contains(')')) {
          final openParen = trimmed.indexOf('(');
          final closeParen = trimmed.indexOf(')');
          label = trimmed.substring(openParen + 1, closeParen).trim();
          val = trimmed.substring(0, openParen).replaceAll(r'R$', '').trim();
        } else if (trimmed.contains(':')) {
          final parts = trimmed.split(':');
          label = parts[0].trim();
          val = parts.sublist(1).join(':').replaceAll(r'R$', '').trim();
        }
        String min = val;
        String max = '';
        if (val.contains(' a ')) {
          final p = val.split(' a ');
          min = p[0].trim();
          max = p.length > 1 ? p[1].trim() : '';
        } else if (val.contains('-')) {
          final p = val.split('-');
          min = p[0].trim();
          max = p.length > 1 ? p[1].trim() : '';
        }
        _ticketCtrls.add(_TicketItemControllers(
          label: label,
          type: type,
          min: formatThousandsPtBr(min),
          max: formatThousandsPtBr(max),
        ));
      }
    }
    if (_ticketCtrls.isEmpty) {
      _ticketCtrls.add(_TicketItemControllers(label: 'Serviço Principal', type: 'Único', min: '', max: ''));
    }

    _facilidadeEncontrarCtrl = TextEditingController(text: md.facilidadeEncontrar);
    _facilidadeReunioesCtrl = TextEditingController(text: md.facilidadeReunioes);
    _potencialEconomicoCtrl = TextEditingController(text: md.potencialEconomico);

    final mg = n.moneyGap;
    _ondeDinheiroPerdidoCtrl =
        TextEditingController(text: mg.ondeDinheiroPerdido);
    _comoGeramClientesHojeCtrl =
        TextEditingController(text: mg.comoGeramClientesHoje);
    _ondePerdaOportunidadeCtrl =
        TextEditingController(text: mg.ondePerdaOportunidade);
    _oQueDependeManualCtrl =
        TextEditingController(text: mg.oQueDependeManual);
    _ondeLeadsReceitaEscapamCtrl =
        TextEditingController(text: mg.ondeLeadsReceitaEscapam);
    _problemaApareceRepetidamenteCtrl =
        TextEditingController(text: mg.problemaApareceRepetidamente);
    _problemaMaisCaroCtrl =
        TextEditingController(text: mg.problemaMaisCaro);

    _valueLosses = [...n.opportunity.valueLosses];
    _stakeholders = [...n.opportunity.stakeholders];
    _questions = [...n.solution.firstConversationQuestions];

    // Registra listeners de auto-save em todos os controllers
    void addAutoSave(TextEditingController ctrl) {
      ctrl.addListener(_scheduleAutoSave);
    }
    addAutoSave(_nameCtrl);
    addAutoSave(_descCtrl);
    addAutoSave(_whyMarketCtrl);
    addAutoSave(_whyNowCtrl);
    addAutoSave(_thesisCtrl);
    addAutoSave(_whatToSellCtrl);
    addAutoSave(_startWithCutCtrl);
    addAutoSave(_trackResultCtrl);
    addAutoSave(_oppMonthCtrl);
    addAutoSave(_convImpCtrl);
    addAutoSave(_marginSaleCtrl);
    addAutoSave(_implCtrl);
    addAutoSave(_recCtrl);
    for (final c in _opStepCtrls) {
      addAutoSave(c);
    }
    addAutoSave(_cidadeFocoCtrl);
    addAutoSave(_numEmpresasMinCtrl);
    addAutoSave(_numEmpresasMaxCtrl);
    addAutoSave(_crescimentoMinCtrl);
    addAutoSave(_crescimentoMaxCtrl);
    addAutoSave(_capacidadeMinCtrl);
    addAutoSave(_capacidadeMaxCtrl);
    addAutoSave(_receitaMinCtrl);
    addAutoSave(_receitaMaxCtrl);
    addAutoSave(_ltvMinCtrl);
    addAutoSave(_ltvMaxCtrl);
    for (final tc in _ticketCtrls) {
      addAutoSave(tc.labelCtrl);
      addAutoSave(tc.minCtrl);
      addAutoSave(tc.maxCtrl);
    }
    addAutoSave(_facilidadeEncontrarCtrl);
    addAutoSave(_facilidadeReunioesCtrl);
    addAutoSave(_potencialEconomicoCtrl);
    addAutoSave(_ondeDinheiroPerdidoCtrl);
    addAutoSave(_comoGeramClientesHojeCtrl);
    addAutoSave(_ondePerdaOportunidadeCtrl);
    addAutoSave(_oQueDependeManualCtrl);
    addAutoSave(_ondeLeadsReceitaEscapamCtrl);
    addAutoSave(_problemaApareceRepetidamenteCtrl);
    addAutoSave(_problemaMaisCaroCtrl);
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();

    _nameCtrl.dispose();
    _descCtrl.dispose();
    _whyMarketCtrl.dispose();
    _whyNowCtrl.dispose();
    _thesisCtrl.dispose();
    _whatToSellCtrl.dispose();
    _startWithCutCtrl.dispose();
    _trackResultCtrl.dispose();
    _oppMonthCtrl.dispose();
    _convImpCtrl.dispose();
    _marginSaleCtrl.dispose();
    _implCtrl.dispose();
    _recCtrl.dispose();
    for (final c in _opStepCtrls) {
      c.dispose();
    }
    _cidadeFocoCtrl.dispose();
    _numEmpresasMinCtrl.dispose();
    _numEmpresasMaxCtrl.dispose();
    _numEmpresasCtrl.dispose();
    _crescimentoMinCtrl.dispose();
    _crescimentoMaxCtrl.dispose();
    _crescimentoMercadoCtrl.dispose();
    _capacidadeMinCtrl.dispose();
    _capacidadeMaxCtrl.dispose();
    _capacidadeMaximaCtrl.dispose();
    _receitaMinCtrl.dispose();
    _receitaMaxCtrl.dispose();
    _receitaMediaAnualCtrl.dispose();
    _ltvMinCtrl.dispose();
    _ltvMaxCtrl.dispose();
    _ltvEstimadoCtrl.dispose();
    _ticketMedioAovCtrl.dispose();
    for (final tc in _ticketCtrls) {
      tc.dispose();
    }
    _facilidadeEncontrarCtrl.dispose();
    _facilidadeReunioesCtrl.dispose();
    _potencialEconomicoCtrl.dispose();
    _ondeDinheiroPerdidoCtrl.dispose();
    _comoGeramClientesHojeCtrl.dispose();
    _ondePerdaOportunidadeCtrl.dispose();
    _oQueDependeManualCtrl.dispose();
    _ondeLeadsReceitaEscapamCtrl.dispose();
    _problemaApareceRepetidamenteCtrl.dispose();
    _problemaMaisCaroCtrl.dispose();
    super.dispose();
  }

  void _copyAiResearchPrompt() {
    final nicho = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim()
        : 'Nicho Selecionado';

    final prompt = StringBuffer();
    prompt.writeln('# 🎯 PROMPT DE PESQUISA DE MERCADO COM IA (GROWTHAI / FLOWOS)');
    prompt.writeln('Atue como um estrategista sênior especializado em pesquisa de mercado, dimensionamento quantitativo e soluções de inteligência artificial aplicada.');
    prompt.writeln();
    prompt.writeln('## 📌 CONTEXTO DO ESTUDO:');
    prompt.writeln('- **Segmento / Nicho:** $nicho');
    prompt.writeln();
    prompt.writeln('## 📋 PERGUNTAS DE PESQUISA PARA RESPONDER:');
    prompt.writeln('Pesquise detalhadamente e responda cada uma das perguntas abaixo com estimativas numéricas realistas, faixas de valores e justificativas práticas para o mercado de **$nicho**:');
    prompt.writeln();
    prompt.writeln('### 1. MARKET DATA & INDICADORES ECONÔMICOS');
    prompt.writeln('1.1. **N° de negócios:** Qual a faixa estimada de estabelecimentos/empresas ativas desse segmento (mínimo e máximo)?');
    prompt.writeln('1.2. **Crescimento Anual:** Qual a faixa de taxa média estimada de crescimento anual deste setor (% a.a., mínimo e máximo)?');
    prompt.writeln('1.3. **Capacidade Máxima:** Qual a faixa típica de capacidade de atendimento/clientes que um negócio desse porte suporta por mês (mínimo e máximo)?');
    prompt.writeln('1.4. **Receita Anual:** Qual a faixa de faturamento anual típico (mínimo e máximo, ex.: 480.000 a 1.800.000) de uma empresa deste nicho e porte?');
    prompt.writeln('1.5. **LTV estimado:** Qual a faixa de valor médio gerado por cliente ao longo da retenção (mínimo e máximo, ex.: 1.800 a 6.500)?');
    prompt.writeln('1.6. **Ticket médio:** Quais são os valores médios cobrados por avaliação/serviço de entrada e pelos serviços principais (ex.: 150 a 350, ou 2.000 a 4.000)?');
    prompt.writeln('1.7. **Facilidade de encontrar decisores (1 a 5):** Quão acessíveis são os sócios/donos em canais digitais (Google Maps, Instagram, WhatsApp)?');
    prompt.writeln('1.8. **Facilidade de reuniões comerciais (1 a 5):** Quão receptivos os proprietários costumam ser para reuniões de melhoria comercial e IA?');
    prompt.writeln('1.9. **Potencial econômico geral (1 a 5):** Qual o nível de viabilidade para pagar um setup inicial + mensalidade recorrente?');
    prompt.writeln();
    prompt.writeln('### 💡 FORMATO DE RESPOSTA DESEJADO:');
    prompt.writeln('- **Respostas diretas e objetivas:** Para cada item acima, entregue as faixas numéricas estimadas e uma justificativa curta (1 a 2 linhas).');
    prompt.writeln('- **Valores e métricas:** Use sempre o separador de milhar brasileiro (ex.: 2.000, 480.000, 1.800.000).');

    Clipboard.setData(ClipboardData(text: prompt.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Prompt de pesquisa com IA copiado para a área de transferência!',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _copyMoneyGapAiPrompt() {
    final nicho = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim()
        : 'Nicho Selecionado';

    final prompt = StringBuffer();
    prompt.writeln('# 🎯 CONTINUAÇÃO DA PESQUISA COM IA — LACUNA DE DINHEIRO (MONEY GAP)');
    prompt.writeln('No mesmo chat e contexto do estudo de mercado anterior para o nicho de **$nicho**, aprofunde a investigação sobre os gargalos operacionais e vazamentos de margem financeira.');
    prompt.writeln();
    prompt.writeln('## 📋 PERGUNTAS SOBRE A LACUNA DE DINHEIRO:');
    prompt.writeln('1. **Onde o dinheiro está sendo perdido?** (Vazamento de margem, tempo e contratos)');
    prompt.writeln('2. **Como esses negócios geram clientes hoje?** (Canais de aquisição, atrito e esforço comercial)');
    prompt.writeln('3. **Onde existe perda de oportunidade?** (No-shows, fora de horário, follow-up tardio)');
    prompt.writeln('4. **O que ainda depende de processos manuais?** (Tarefas rotineiras manuais que poderiam ser automatizadas com IA)');
    prompt.writeln('5. **Onde leads, vendas ou receita escapam?** (Etapa exata de atrito ou esfriamento no funil)');
    prompt.writeln('6. **Qual problema aparece repetidamente?** (A dor crônica diária mais frequente dos donos/gestores)');
    prompt.writeln('7. **Qual desses problemas parece ser o mais CARO para o negócio?** (O gargalo financeiramente mais pesado)');
    prompt.writeln();
    prompt.writeln('### ⚠️ INSTRUÇÕES OBRIGATÓRIAS DE TAMANHO E FORMATO:');
    prompt.writeln('- **SEM TEXTÕES NEM SUBTÓPICOS:** NUNCA divida as respostas em vários títulos, marcadores ou múltiplos parágrafos.');
    prompt.writeln('- **APENAS 1 ÚNICO PARÁGRAFO COMPACTO (2 a 4 linhas por pergunta):** Conecte causas, números reais e impactos de forma contínua e densa, pronta para colar diretamente no formulário.');
    prompt.writeln();
    prompt.writeln('**Exemplo exato do padrão de resposta esperado para cada pergunta:**');
    prompt.writeln('> *"Eles perdem margem líquida com o prejuízo fixo de R\$ 85 a R\$ 160 por hora ociosa em faltas sem aviso, o triplo do CAC pelo desperdício de 60% dos leads pagos no WhatsApp por mau atendimento, a perda de 70% dos orçamentos de R\$ 4 mil a R\$ 10 mil sem acompanhamento pós-consulta e a desistência de pacientes de ortodontia após três meses sem cobrança das manutenções de R\$ 120."*');

    Clipboard.setData(ClipboardData(text: prompt.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Perguntas da Lacuna de Dinheiro copiadas para a área de transferência! Cole no mesmo chat da IA.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFFF43F5E),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _copyNicheScoreAiPrompt() {
    final nicho = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim()
        : 'Nicho Selecionado';

    final prompt = StringBuffer();
    prompt.writeln('# 🎯 CONTINUAÇÃO DA PESQUISA COM IA — PONTUAÇÃO DE NICHO (1 A 5)');
    prompt.writeln('No mesmo chat e contexto do estudo de mercado anterior para o nicho de **$nicho**, realize a avaliação quantitativa da atratividade e viabilidade do nicho.');
    prompt.writeln();
    prompt.writeln('Para cada um dos 10 critérios abaixo, atribua uma **nota inteira de 1 a 5** (1 = muito fraco/desfavorável, 5 = excelente/altamente favorável) acompanhada de uma justificativa ultra-curta e objetiva (1 a 2 frases) baseada na realidade prática do mercado:');
    prompt.writeln();
    prompt.writeln('## 📋 OS 10 CRITÉRIOS DE AVALIAÇÃO DO NICHO (NOTAS DE 1 A 5):');
    prompt.writeln('1. **Mercado grande (1 a 5):** Volume de empresas e tamanho do mercado endereçável na praça.');
    prompt.writeln('2. **Mercado crescendo (1 a 5):** Taxa de expansão, abertura de novos negócios e investimentos no setor.');
    prompt.writeln('3. **Capacidade financeira (1 a 5):** Poder de compra para pagar setup de entrada e mensalidade de IA.');
    prompt.writeln('4. **Dor frequente (1 a 5):** O gargalo operacional ou comercial acontece diariamente/semanalmente?');
    prompt.writeln('5. **Dor financeiramente relevante (1 a 5):** O problema drena faturamento ou gera prejuízo mensurável?');
    prompt.writeln('6. **Fácil de encontrar empresas (1 a 5):** Acesso a listas, Google Maps, Instagram e identificação dos decisores.');
    prompt.writeln('7. **Fácil de gerar reuniões (1 a 5):** Receptividade dos donos/sócios para reuniões comerciais e propostas.');
    prompt.writeln('8. **Valor gerado é mensurável (1 a 5):** Clareza do ROI da solução em vendas extras ou horas economizadas.');
    prompt.writeln('9. **IA consegue fechar o gap (1 a 5):** Viabilidade de agentes e automações resolverem o gargalo com perfeição.');
    prompt.writeln('10. **Potencial de recorrência (1 a 5):** Necessidade contínua de acompanhamento gerando mensalidade estável.');
    prompt.writeln();
    prompt.writeln('### 💡 FORMATO DE RESPOSTA DESEJADO:');
    prompt.writeln('- Apresente os 10 itens numerados com a [Nota de 1 a 5], justificativa de no máximo 2 frases por item (sem textões) e o somatório total da Pontuação do Nicho (10 a 50 pontos).');

    Clipboard.setData(ClipboardData(text: prompt.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Perguntas de Pontuação de Nicho copiadas para a área de transferência! Cole no mesmo chat da IA.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF6366F1),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _copyOpportunityAiPrompt() {
    final nicho = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim()
        : 'Nicho Selecionado';

    final prompt = StringBuffer();
    prompt.writeln('# 🎯 CONTINUAÇÃO DA PESQUISA COM IA — OPORTUNIDADE & TESE DO NICHO');
    prompt.writeln('No mesmo chat e contexto do estudo de mercado anterior para o nicho de **$nicho**, aprofunde a análise estratégica da oportunidade:');
    prompt.writeln();
    prompt.writeln('## 📋 PERGUNTAS SOBRE A OPORTUNIDADE:');
    prompt.writeln('1. **Por que este mercado?** (Apresente a justificativa estratégica central em 1 parágrafo compacto)');
    prompt.writeln('2. **Por que agora?** (Timing e avanço da IA em 1 parágrafo compacto)');
    prompt.writeln('3. **A Tese da Oportunidade:** (Redija uma tese clara de 2 a 4 linhas explicando por que empresas desse nicho precisam de infraestrutura de IA agora)');
    prompt.writeln('4. **Onde o negócio perde valor (Gargalos críticos):** Liste de 3 a 4 pontos práticos condensados (título do gargalo, efeito no negócio e impacto financeiro).');
    prompt.writeln('5. **Quem precisa enxergar esse valor (Decisores / Stakeholders):** Indique 2 a 3 papéis-chave e o que cada um precisa ver para aprovar.');
    prompt.writeln();
    prompt.writeln('### ⚠️ INSTRUÇÕES DE FORMATO:');
    prompt.writeln('- **SEM TEXTÕES:** Responda de forma ultra-sintética, com respostas diretas em 1 único parágrafo compacto por campo (2 a 4 linhas), prontas para colar no Playbook.');

    Clipboard.setData(ClipboardData(text: prompt.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Perguntas de Oportunidade copiadas para a área de transferência! Cole no chat da IA.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _copyPersonaAiPrompt() {
    final nicho = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim()
        : 'Nicho Selecionado';

    final prompt = StringBuffer();
    prompt.writeln('# 👤 PROMPT COMPLETO PARA CRIAR PERSONA DECISORA COM IA (FLOWOS / TRIFORCE)');
    prompt.writeln('Atue como especialista sênior em psicologia de consumo B2B/B2C, mapeamento de decisores e copywriting de alta conversão.');
    prompt.writeln('No mesmo contexto do nicho de **$nicho**, crie o perfil detalhado da **PERSONA DECISORA** preenchendo de forma ultra-concisa cada um dos 12 campos necessários para o sistema:');
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln();
    prompt.writeln('### 1. Nome da Persona');
    prompt.writeln('Crie um nome representativo com cargo/função (Ex.: "Dr. Ricardo — Médico Proprietário de Clínica Particular").');
    prompt.writeln();
    prompt.writeln('### 2. Cliente Ideal Inicial (Perfil)');
    prompt.writeln('Quem é essa pessoa, qual o tamanho da operação e em que momento/contexto ela toma decisões? (1 a 2 frases)');
    prompt.writeln();
    prompt.writeln('### 3. Características Principais');
    prompt.writeln('Liste de 4 a 6 características demográficas e comportamentais curtas.');
    prompt.writeln();
    prompt.writeln('### 4. Mentalidade e Dores (Ponto A)');
    prompt.writeln('Frustrações centrais e diárias resumidas em 1 parágrafo curto.');
    prompt.writeln();
    prompt.writeln('### 5. Problema Central');
    prompt.writeln('O gargalo #1 que trava a empresa em 1 frase direta.');
    prompt.writeln();
    prompt.writeln('### 6. Custo da Inação');
    prompt.writeln('Impacto financeiro e estresse se não resolver nos próximos 6 a 12 meses (1 parágrafo curto).');
    prompt.writeln();
    prompt.writeln('### 7. Desejos (Ponto B)');
    prompt.writeln('Alívios imediatos que ela busca (1 parágrafo curto).');
    prompt.writeln();
    prompt.writeln('### 8. Aspirações');
    prompt.writeln('Visão de médio/longo prazo (1 parágrafo curto).');
    prompt.writeln();
    prompt.writeln('### 9. Transformação Aspiracional');
    prompt.writeln('Em 1 frase: "De [situação desgastante] para [situação de controle e lucro]".');
    prompt.writeln();
    prompt.writeln('### 10. Frases que Representam a Realidade (Falas Reais)');
    prompt.writeln('Liste 4 a 5 falas reais curtas entre aspas.');
    prompt.writeln();
    prompt.writeln('### 11. Objeções Comerciais e Respostas Estratégicas');
    prompt.writeln('3 principais objeções com respostas rápidas de 1 linha.');
    prompt.writeln();
    prompt.writeln('### 12. Observações Internas');
    prompt.writeln('Dica tática de abordagem direta (1 a 2 frases).');
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln('### ⚠️ INSTRUÇÕES DE FORMATO:');
    prompt.writeln('- **RESPOSTAS COMPACTAS:** Sem textões explicativos ou preâmbulos, respostas de 1 a 3 linhas por campo prontas para copiar para o formulário da Persona.');

    Clipboard.setData(ClipboardData(text: prompt.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Prompt para Criar Persona copiado! Cole na IA para receber os 12 campos preenchidos.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFFFDA4AF),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _copyGapAnalysisAiPrompt() {
    final nicho = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim()
        : 'Nicho Selecionado';

    final prompt = StringBuffer();
    prompt.writeln('# 🎯 CONTINUAÇÃO DA PESQUISA COM IA — ANÁLISE DE LACUNAS (GAP ANALYSIS)');
    prompt.writeln('No mesmo chat e contexto do estudo de mercado para o nicho de **$nicho**, aprofunde a investigação da Análise de Lacunas nas 4 partes estruturadas:');
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln();
    prompt.writeln('### PARTE A: O PROBLEMA CENTRAL (PROBLEMA Nº 1)');
    prompt.writeln('1. **Qual problema vamos atacar?** (Descreva o gargalo crítico em 1 frase direta)');
    prompt.writeln('2. **Em que momento da jornada ele acontece?** (Etapa exata de atendimento/venda)');
    prompt.writeln('3. **O que a empresa perde quando isso acontece?** (Faturamento e horas em 1 parágrafo compacto)');
    prompt.writeln('4. **Como o mercado tenta resolver isso hoje?** (Abordagens comuns e manuais)');
    prompt.writeln('5. **Por que o processo atual é insuficiente?** (Por que o método antigo falha)');
    prompt.writeln();
    prompt.writeln('### PARTE B: O MÉTODO ANTIGO (THE OLD WAY)');
    prompt.writeln('1. **Método atual:** A rotina prática e manual das empresas (1 parágrafo curto)');
    prompt.writeln('2. **Ineficiência:** Por que gera erros e estresse (1 parágrafo curto)');
    prompt.writeln('3. **Impacto financeiro:** Onde o prejuízo aparece em R\$ (1 parágrafo curto)');
    prompt.writeln();
    prompt.writeln('### PARTE C: CADEIA DE CONSEQUÊNCIAS (CONSEQUENCE CHAIN)');
    prompt.writeln('1. **1ª Ordem (Efeito imediato):** O que acontece imediatamente (1 frase)');
    prompt.writeln('2. **2ª Ordem (Efeito secundário):** O impacto na equipe/agenda (1 frase)');
    prompt.writeln('3. **3ª Ordem (Consequência final):** O prejuízo cumulativo no caixa (1 frase)');
    prompt.writeln();
    prompt.writeln('### PARTE D: PROVAS & EVIDÊNCIAS DE MERCADO');
    prompt.writeln('1. **Dado / Benchmark:** Estimativa percentual comprovada de perda.');
    prompt.writeln('2. **Caso / Exemplo:** Cenário real e prático em 2 linhas.');
    prompt.writeln('3. **Evidência pública:** Onde o problema é visível (Google Maps, WhatsApp, etc.).');
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln('### ⚠️ INSTRUÇÕES DE FORMATO:');
    prompt.writeln('- **SEM TEXTÕES:** Responda em parágrafos únicos e condensados (1 a 3 linhas por item), prontos para colar diretamente no Playbook.');

    Clipboard.setData(ClipboardData(text: prompt.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Perguntas de Análise de Lacunas copiadas para a área de transferência! Cole no chat da IA.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF0891B2),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _copySolutionAiPrompt() {
    final nicho = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim()
        : 'Nicho Selecionado';

    final prompt = StringBuffer();
    prompt.writeln('# 🎯 CONTINUAÇÃO DA PESQUISA COM IA — SOLUÇÃO & FLUXO OPERACIONAL');
    prompt.writeln('No mesmo chat e contexto do estudo de mercado para o nicho de **$nicho**, desenhe a solução de IA e o fluxo operacional de ponta a ponta:');
    prompt.writeln();
    prompt.writeln('## 📋 ESTRUTURA DA SOLUÇÃO PARA O NICHO:');
    prompt.writeln();
    prompt.writeln('### 1. FLUXO OPERACIONAL (OPERAÇÃO DO INÍCIO AO FIM COM IA):');
    prompt.writeln('- **01 / Contexto:** Como a IA identifica a origem do contato, histórico e motivo do atendimento logo na chegada (1 frase prática).');
    prompt.writeln('- **02 / Qualificação:** O que a IA analisa para filtrar necessidade, urgência e perfil antes de avançar (1 frase prática).');
    prompt.writeln('- **03 / Próximo Passo:** Como a IA conduz o lead para agendamento, reunião ou proposta de imediato (1 frase prática).');
    prompt.writeln('- **04 / Acompanhamento:** Como funciona o follow-up automático e lembretes para evitar no-show e esfriamento (1 frase prática).');
    prompt.writeln('- **05 / Continuidade:** Como a IA reativa contatos antigos, solicita feedback e gera recompra ou indicações (1 frase prática).');
    prompt.writeln();
    prompt.writeln('### 2. O QUE VOCÊ PODE VENDER:');
    prompt.writeln('- **O que vender:** Resumo da infraestrutura de IA ou produto/serviço ofertado para resolver o maior gargalo deste nicho (1 parágrafo compacto de 2 a 3 linhas).');
    prompt.writeln('- **Comece com um recorte:** O recorte inicial mais rápido e seguro de implementar para gerar ROI imediato e destravar a venda (1 parágrafo compacto de 1 a 2 linhas).');
    prompt.writeln('- **Acompanhe o resultado:** 2 a 3 métricas-chave que provam objetivamente que a operação gerou caixa ou economia de horas.');
    prompt.writeln();
    prompt.writeln('### 3. DIAGNÓSTICO COMERCIAL (PERGUNTAS PARA A 1ª CONVERSA):');
    prompt.writeln('- Liste de 4 a 5 perguntas estratégicas e diretas para abrir a dor e levantar os números da operação na reunião de vendas com o dono/gestor.');
    prompt.writeln();
    prompt.writeln('### ⚠️ INSTRUÇÕES DE FORMATO:');
    prompt.writeln('- **SEM TEXTÕES:** Responda de forma ultra-sintética e prática, pronta para colar diretamente nos campos da aba Solução.');

    Clipboard.setData(ClipboardData(text: prompt.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Perguntas de Solução copiadas para a área de transferência! Cole no chat da IA.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF6366F1),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _copyAccountAiPrompt() {
    final nicho = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim()
        : 'Nicho Selecionado';

    final prompt = StringBuffer();
    prompt.writeln('# 🎯 CONTINUAÇÃO DA PESQUISA COM IA — A CONTA & SIMULADOR DE OPORTUNIDADE');
    prompt.writeln('No mesmo chat e contexto do estudo de mercado para o nicho de **$nicho**, forneça estimativas numéricas realistas para a simulação de oportunidade financeira e o escopo da oferta:');
    prompt.writeln();
    prompt.writeln('## 📋 PARÂMETROS DA CONTA & ESCOPO:');
    prompt.writeln();
    prompt.writeln('### 1. SIMULADOR DE OPORTUNIDADE (MÉTRICAS TÍPICAS DO NICHO):');
    prompt.writeln('1. **Oportunidades por mês:** Qual o volume típico de contatos/leads/oportunidades que uma empresa média desse nicho recebe por mês (apenas o número inteiro, ex.: 150 a 300)?');
    prompt.writeln('2. **Melhora na conversão (%):** Qual a taxa realista de aumento na conversão de vendas/agendamentos ao implantar IA com atendimento rápido e follow-up (apenas a porcentagem, ex.: 4% a 8%)?');
    prompt.writeln('3. **Margem de contribuição por venda (R\$):** Qual o lucro bruto/margem líquida média por cliente novo ou serviço fechado (ex.: R\$ 350 a R\$ 1.200)?');
    prompt.writeln();
    prompt.writeln('### 2. ESCOPO DA OFERTA:');
    prompt.writeln('- **01 / Implantação (Setup inicial):** Descreva o escopo prático de entrega técnica, mapeamento e ativação em 1 parágrafo compacto de 2 a 3 linhas.');
    prompt.writeln('- **02 / Recorrência (Mensalidade):** Descreva as rotinas contínuas de acompanhamento, otimização de prompts e suporte em 1 parágrafo compacto de 2 a 3 linhas.');
    prompt.writeln();
    prompt.writeln('### ⚠️ INSTRUÇÕES DE FORMATO:');
    prompt.writeln('- **SEM TEXTÕES:** Responda com clareza matemática e objetividade, números reais com separador de milhar brasileiro (ex.: 1.500, 20.000).');

    Clipboard.setData(ClipboardData(text: prompt.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Perguntas de "A Conta" copiadas para a área de transferência! Cole no chat da IA.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _copyCostsAiPrompt() {
    final nicho = _nameCtrl.text.trim().isNotEmpty
        ? _nameCtrl.text.trim()
        : 'Nicho Selecionado';

    final prompt = StringBuffer();
    prompt.writeln('# 🎯 CONTINUAÇÃO DA PESQUISA COM IA — CUSTOS OPERACIONAIS DO NICHO');
    prompt.writeln('No mesmo chat e contexto do estudo de mercado para o nicho de **$nicho**, estime a estrutura típica de custos operacionais mensais de uma empresa deste setor:');
    prompt.writeln();
    prompt.writeln('## 📋 CUSTOS MENSAIS TÍPICOS POR CATEGORIA (VALORES REAIS EM R\$ / MÊS):');
    prompt.writeln();
    prompt.writeln('1. **Equipe:** Cargos operacionais e administrativos indispensáveis (ex.: Recepcionista, Atendente, Operador) com seus salários médios mensais (R\$).');
    prompt.writeln('2. **Aluguel / Estrutura:** Custo médio de locação comercial, condomínio, energia elétrica/ar-condicionado e despesas básicas de consumo (R\$).');
    prompt.writeln('3. **Equipamentos & Sistemas:** Softwares de gestão, mensalidades de sistemas, internet e depreciação/manutenção de maquinário essencial (R\$).');
    prompt.writeln('4. **Marketing:** Verba média mensal investida em aquisição de clientes (Meta Ads, Google Ads) ou serviços de agência (R\$).');
    prompt.writeln();
    prompt.writeln('### ⚠️ INSTRUÇÕES DE FORMATO:');
    prompt.writeln('- **DIRETO E OBJETIVO:** Para cada categoria, cite os itens principais com os valores estimados em R\$/mês (ex.: Recepcionista: R\$ 1.800 a R\$ 2.400/mês, Aluguel comercial: R\$ 2.500 a R\$ 4.500/mês). Sem textões acadêmicos.');

    Clipboard.setData(ClipboardData(text: prompt.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Perguntas de Custos copiadas para a área de transferência! Cole no chat da IA.',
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

  double _parseNum(String raw, double fallback) {
    final cleaned = raw.trim().replaceAll('.', '').replaceAll(',', '.');
    return double.tryParse(cleaned) ??
        double.tryParse(raw.trim().replaceAll(',', '.')) ??
        fallback;
  }

  MarketNicheAccount _currentAccount() => MarketNicheAccount(
    monthlyOpportunities: _parseNum(_oppMonthCtrl.text, 0),
    conversionImprovementPercent:
        double.tryParse(_convImpCtrl.text.trim().replaceAll(',', '.')) ?? 0,
    contributionMarginPerSale: _parseNum(_marginSaleCtrl.text, 0),
    implementationDescription: _implCtrl.text.trim(),
    recurrenceDescription: _recCtrl.text.trim(),
  );

  MarketNicheMarketData _currentMarketData() {
    final tickets = <MarketTicketItem>[];
    for (final tc in _ticketCtrls) {
      final label = tc.labelCtrl.text.trim();
      final min = tc.minCtrl.text.trim();
      final max = tc.maxCtrl.text.trim();
      if (label.isNotEmpty || min.isNotEmpty || max.isNotEmpty) {
        tickets.add(MarketTicketItem(
          label: label,
          type: tc.type,
          min: min,
          max: max,
        ));
      }
    }

    final numMin = _numEmpresasMinCtrl.text.trim();
    final numMax = _numEmpresasMaxCtrl.text.trim();
    final numFull = (numMin.isNotEmpty && numMax.isNotEmpty)
        ? '$numMin a $numMax'
        : (numMin.isNotEmpty ? numMin : (numMax.isNotEmpty ? numMax : _numEmpresasCtrl.text.trim()));

    final crescMin = _crescimentoMinCtrl.text.trim();
    final crescMax = _crescimentoMaxCtrl.text.trim();
    final crescFull = (crescMin.isNotEmpty && crescMax.isNotEmpty)
        ? '$crescMin% a $crescMax%'
        : (crescMin.isNotEmpty ? '$crescMin%' : (crescMax.isNotEmpty ? '$crescMax%' : _crescimentoMercadoCtrl.text.trim()));

    final capMin = _capacidadeMinCtrl.text.trim();
    final capMax = _capacidadeMaxCtrl.text.trim();
    final capFull = (capMin.isNotEmpty && capMax.isNotEmpty)
        ? '$capMin a $capMax'
        : (capMin.isNotEmpty ? capMin : (capMax.isNotEmpty ? capMax : _capacidadeMaximaCtrl.text.trim()));

    final recMin = _receitaMinCtrl.text.trim();
    final recMax = _receitaMaxCtrl.text.trim();
    final recFull = (recMin.isNotEmpty && recMax.isNotEmpty)
        ? 'R\$ $recMin a R\$ $recMax'
        : (recMin.isNotEmpty
            ? 'R\$ $recMin'
            : (recMax.isNotEmpty
                ? 'R\$ $recMax'
                : _receitaMediaAnualCtrl.text.trim()));

    final ltvMinVal = _ltvMinCtrl.text.trim();
    final ltvMaxVal = _ltvMaxCtrl.text.trim();
    final ltvFull = (ltvMinVal.isNotEmpty && ltvMaxVal.isNotEmpty)
        ? 'R\$ $ltvMinVal a R\$ $ltvMaxVal'
        : (ltvMinVal.isNotEmpty
            ? 'R\$ $ltvMinVal'
            : (ltvMaxVal.isNotEmpty
                ? 'R\$ $ltvMaxVal'
                : _ltvEstimadoCtrl.text.trim()));

    final ticketsFormatted = tickets.isNotEmpty
        ? tickets
            .map((t) {
              final rangeStr = (t.min.isNotEmpty && t.max.isNotEmpty)
                  ? 'R\$ ${t.min} a R\$ ${t.max}'
                  : (t.min.isNotEmpty
                      ? 'R\$ ${t.min}'
                      : (t.max.isNotEmpty ? 'R\$ ${t.max}' : ''));
              final labelStr = t.label.isNotEmpty ? t.label : 'Ticket';
              return '$labelStr: $rangeStr (${t.type})';
            })
            .join('\n')
        : _ticketMedioAovCtrl.text.trim();

    return MarketNicheMarketData(
      cidadeFoco: _cidadeFocoCtrl.text.trim(),
      numEmpresasMin: numMin,
      numEmpresasMax: numMax,
      numEmpresas: numFull,
      crescimentoMin: crescMin,
      crescimentoMax: crescMax,
      crescimentoMercado: crescFull,
      capacidadeMin: capMin,
      capacidadeMax: capMax,
      capacidadeMaxima: capFull,
      receitaMin: recMin,
      receitaMax: recMax,
      receitaMediaAnual: recFull,
      ltvMin: ltvMinVal,
      ltvMax: ltvMaxVal,
      ltvEstimado: ltvFull,
      tickets: tickets,
      ticketMedioAov: ticketsFormatted,
      facilidadeEncontrar: _facilidadeEncontrarCtrl.text.trim(),
      facilidadeReunioes: _facilidadeReunioesCtrl.text.trim(),
      potencialEconomico: _potencialEconomicoCtrl.text.trim(),
    );
  }

  MarketNicheMoneyGap _currentMoneyGap() => MarketNicheMoneyGap(
    ondeDinheiroPerdido: _ondeDinheiroPerdidoCtrl.text.trim(),
    comoGeramClientesHoje: _comoGeramClientesHojeCtrl.text.trim(),
    ondePerdaOportunidade: _ondePerdaOportunidadeCtrl.text.trim(),
    oQueDependeManual: _oQueDependeManualCtrl.text.trim(),
    ondeLeadsReceitaEscapam: _ondeLeadsReceitaEscapamCtrl.text.trim(),
    problemaApareceRepetidamente: _problemaApareceRepetidamenteCtrl.text.trim(),
    problemaMaisCaro: _problemaMaisCaroCtrl.text.trim(),
  );

  MarketNiche _buildCurrentNiche() {
    final name = _nameCtrl.text.trim();
    final steps = <MarketOperationStep>[];
    for (int i = 0; i < kEmptyOperationSteps.length; i++) {
      final def = kEmptyOperationSteps[i];
      steps.add(
        MarketOperationStep(
          code: def.code,
          title: def.title,
          description: _opStepCtrls[i].text.trim(),
        ),
      );
    }

    return MarketNiche(
      id: widget.initialNiche.id,
      name: name.isEmpty ? widget.initialNiche.name : name,
      description: _descCtrl.text.trim(),
      opportunity: MarketNicheOpportunity(
        thesis: _thesisCtrl.text.trim(),
        valueLosses: _valueLosses,
        stakeholders: _stakeholders,
      ),
      solution: MarketNicheSolution(
        operationSteps: steps,
        whatToSell: _whatToSellCtrl.text.trim(),
        startWithCut: _startWithCutCtrl.text.trim(),
        trackResult: _trackResultCtrl.text.trim(),
        firstConversationQuestions: _questions,
      ),
      account: _currentAccount(),
      marketData: _currentMarketData(),
      moneyGap: _currentMoneyGap(),
      score: _score,
      whyMarket: _whyMarketCtrl.text.trim(),
      whyNow: _whyNowCtrl.text.trim(),
      personaIds: _personaIds,
      infrastructureIds: _infrastructureIds,
      gapAnalysis: _gap,
      costs: _costs,
      painMap: widget.initialNiche.painMap,
      status: widget.initialNiche.status,
      lastMappedAt: _lastMappedAt,
    );
  }


  Future<void> _addOrEditValueLoss({
    MarketValueLossItem? existing,
    int? index,
  }) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final effectCtrl = TextEditingController(
      text: existing?.businessEffect ?? '',
    );
    final aiCtrl = TextEditingController(text: existing?.aiInvestigation ?? '');
    final focusCtrl = TextEditingController(text: existing?.focus ?? '');

    final saved = await showDialog<MarketValueLossItem>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text(
          existing == null
              ? 'Adicionar ponto onde perde valor'
              : 'Editar perda de valor',
          style: alnText(15, weight: FontWeight.w700),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Onde o negócio perde valor (Gargalo)',
                    hintText: 'Ex.: Demora no primeiro atendimento no WhatsApp',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: effectCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'EFEITO NO NEGÓCIO',
                    hintText:
                        'Ex.: Leads pagos esfriam e agendam no concorrente',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: aiCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'ONDE INVESTIGAR IA',
                    hintText:
                        'Ex.: Qualificação por IA em menos de 1 minuto + encaixe na agenda',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: focusCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Foco (◎)',
                    hintText:
                        'Ex.: ◎ Margem de contribuição e esforço por oportunidade convertida',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (titleCtrl.text.trim().isEmpty &&
                  effectCtrl.text.trim().isEmpty &&
                  aiCtrl.text.trim().isEmpty &&
                  focusCtrl.text.trim().isEmpty) {
                return;
              }
              Navigator.pop(
                ctx,
                MarketValueLossItem(
                  title: titleCtrl.text.trim(),
                  businessEffect: effectCtrl.text.trim(),
                  aiInvestigation: aiCtrl.text.trim(),
                  focus: focusCtrl.text.trim(),
                ),
              );
            },
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );

    if (saved != null && mounted) {
      setState(() {
        if (index != null) {
          _valueLosses[index] = saved;
        } else {
          _valueLosses.add(saved);
        }
      });
    }
  }

  Future<void> _addOrEditStakeholder({
    MarketStakeholderItem? existing,
    int? index,
  }) async {
    final roleCtrl = TextEditingController(text: existing?.role ?? '');
    final perceptionCtrl = TextEditingController(
      text: existing?.perception ?? '',
    );

    final saved = await showDialog<MarketStakeholderItem>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text(
          existing == null
              ? 'Adicionar quem precisa enxergar esse valor'
              : 'Editar decisor / papel',
          style: alnText(15, weight: FontWeight.w700),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: roleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Quem (Papel / Decisor)',
                  hintText: 'Ex.: Sócio / Diretor Clínico',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: perceptionCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'O que precisa enxergar de valor',
                  hintText:
                      'Ex.: Agenda cheia, menor ociosidade e retorno sobre tráfego',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (roleCtrl.text.trim().isEmpty) return;
              Navigator.pop(
                ctx,
                MarketStakeholderItem(
                  role: roleCtrl.text.trim(),
                  perception: perceptionCtrl.text.trim(),
                ),
              );
            },
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );

    if (saved != null && mounted) {
      setState(() {
        if (index != null) {
          _stakeholders[index] = saved;
        } else {
          _stakeholders.add(saved);
        }
      });
    }
  }

  Future<void> _addOrEditQuestion({String? existing, int? index}) async {
    final qCtrl = TextEditingController(text: existing ?? '');
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text(
          existing == null
              ? 'Adicionar pergunta para a 1ª conversa'
              : 'Editar pergunta',
          style: alnText(15, weight: FontWeight.w700),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: TextField(
            controller: qCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Pergunta estratégica',
              hintText:
                  'Ex.: Quantos contatos chegam por mês e quantos viram agendamento?',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (qCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx, qCtrl.text.trim());
            },
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );

    if (saved != null && mounted) {
      setState(() {
        if (index != null) {
          _questions[index] = saved;
        } else {
          _questions.add(saved);
        }
      });
    }
  }

  Widget _buildTabButton(int index, IconData icon, String label) {
    final isSelected = _selectedTab == index;
    const kCyan = Color(0xFF22D3EE);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => setState(() => _selectedTab = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? kCyan.withValues(alpha: 0.18) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: isSelected ? Border.all(color: kCyan.withValues(alpha: 0.6)) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: isSelected ? kCyan : kAlnTextSec),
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
    const kCyan = Color(0xFF22D3EE);

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF111218),
        border: const Border(
          left: BorderSide(color: Color(0xFF2E3244), width: 1.2),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.65),
            blurRadius: 36,
            offset: const Offset(-12, 0),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Barra Superior Fina de Ações (Notion Style) ──
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: const BoxDecoration(
              color: Color(0xFF13151D),
              border: Border(bottom: BorderSide(color: Color(0xFF222634))),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isCompact = constraints.maxWidth < 920;
                return Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: kCyan.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: kCyan.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.view_sidebar_rounded,
                            size: 13,
                            color: kCyan,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            widget.isNew ? 'NOVO NICHO' : 'PLAYBOOK DO NICHO',
                            style: alnText(
                              10,
                              weight: FontWeight.w800,
                              color: kCyan,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    if (widget.onToggleFullScreen != null)
                      IconButton(
                        tooltip: (widget.isFullScreen ?? false)
                            ? 'Modo lateral (Side peek)'
                            : 'Tela cheia',
                        onPressed: widget.onToggleFullScreen,
                        icon: Icon(
                          (widget.isFullScreen ?? false)
                              ? Icons.close_fullscreen_rounded
                              : Icons.open_in_full_rounded,
                          size: 18,
                          color: Colors.white70,
                        ),
                      ),
                    if (!widget.isNew && widget.initialNiche.name.isNotEmpty) ...[
                      Tooltip(
                        message: 'Abrir Playbook AI-First deste nicho (19 seções)',
                        child: isCompact
                            ? IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.auto_stories_rounded, size: 16, color: Color(0xFF6366F1)),
                                tooltip: 'Playbook',
                                onPressed: () {
                                  final n = _buildCurrentNiche();
                                  widget.onSave(n);
                                  context.go('/alinhamento/business?aba=14&nicheId=${n.id}');
                                },
                              )
                            : FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF6366F1),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  visualDensity: VisualDensity.compact,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                icon: const Icon(Icons.auto_stories_rounded, size: 14),
                                label: const Text(
                                  'Playbook',
                                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                                ),
                                onPressed: () {
                                  final n = _buildCurrentNiche();
                                  widget.onSave(n);
                                  context.go('/alinhamento/business?aba=14&nicheId=${n.id}');
                                },
                              ),
                      ),
                      const SizedBox(width: 6),
                      Tooltip(
                        message: 'Abrir Deck de Slides da Apresentação Comercial para o Cliente',
                        child: isCompact
                            ? IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.slideshow_rounded, size: 16, color: Color(0xFF38BDF8)),
                                tooltip: 'Apresentação',
                                onPressed: () {
                                  final n = _buildCurrentNiche();
                                  widget.onSave(n);
                                  context.push('/alinhamento/business/apresentacao?nicheId=${n.id}');
                                },
                              )
                            : OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF38BDF8),
                                  side: const BorderSide(color: Color(0xFF38BDF8), width: 1.2),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  visualDensity: VisualDensity.compact,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                icon: const Icon(Icons.slideshow_rounded, size: 14),
                                label: const Text(
                                  'Apresentação',
                                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                                ),
                                onPressed: () {
                                  final n = _buildCurrentNiche();
                                  widget.onSave(n);
                                  context.push('/alinhamento/business/apresentacao?nicheId=${n.id}');
                                },
                              ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    if (!isCompact) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: const Color(0xFF10B981).withValues(alpha: 0.35),
                            width: 1,
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.cloud_done_rounded, size: 14, color: Color(0xFF10B981)),
                            SizedBox(width: 5),
                            Text(
                              'Salvo automático',
                              style: TextStyle(
                                color: Color(0xFF10B981),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    IconButton(
                      tooltip: 'Fechar painel',
                      onPressed: () {
                        widget.onSave(_buildCurrentNiche());
                        widget.onClose();
                      },
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          // ── Todo o restante rola junto no mesmo scroll contínuo ──
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_validationError != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.5)),
                      ),
                      child: Text(
                        _validationError!,
                        style: alnText(12, color: const Color(0xFFEF4444)),
                      ),
                    ),

                  // Campos de Título e Descrição
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth > 520;
                      final nameField = TextField(
                        controller: _nameCtrl,
                        onChanged: (_) {
                          if (_validationError != null) {
                            setState(() => _validationError = null);
                          }
                        },
                        style: alnText(14.5, weight: FontWeight.w800),
                        decoration: const InputDecoration(
                          labelText: 'Título do Nicho',
                          hintText: 'Ex.: Clínicas Odontológicas, Academias e Crossfit...',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      );
                      final descField = TextField(
                        controller: _descCtrl,
                        style: alnText(13),
                        decoration: const InputDecoration(
                          labelText: 'Descrição do Nicho',
                          hintText: 'Ex.: Clínicas particulares com alto volume no WhatsApp',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      );
                      if (wide) {
                        return Row(
                          children: [
                            Expanded(flex: 2, child: nameField),
                            const SizedBox(width: 10),
                            Expanded(flex: 3, child: descField),
                          ],
                        );
                      }
                      return Column(
                        children: [
                          nameField,
                          const SizedBox(height: 10),
                          descField,
                        ],
                      );
                    },
                  ),

                  const SizedBox(height: 12),

                  // Controle de Mapeamento (Prompt Supremo e Importação agora ficam na Dashboard)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: ActionChip(
                      avatar: Icon(
                        _lastMappedAt != null ? Icons.event_available_rounded : Icons.event_busy_rounded,
                        size: 14,
                        color: _lastMappedAt != null ? const Color(0xFF10B981) : kAlnTextSec,
                      ),
                      label: Text(
                        _lastMappedAt != null
                            ? 'Mapeado: ${MarketNiche(id: '', name: '', lastMappedAt: _lastMappedAt).lastMappedLabel}'
                            : 'Marcar mapeamento agora',
                        style: alnText(
                          11,
                          weight: FontWeight.w700,
                          color: _lastMappedAt != null ? const Color(0xFF10B981) : kAlnTextSec,
                        ),
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        setState(() => _lastMappedAt = DateTime.now().toIso8601String());
                        widget.onSave(_buildCurrentNiche());
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('🗓️ Data do mapeamento atualizada para agora!')),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Seletor das 4 Abas do Playbook
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B0D13),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFF222634)),
                      ),
                      child: Row(
                        children: [
                          _buildTabButton(0, Icons.table_chart_outlined, 'Market Data'),
                          _buildTabButton(1, Icons.trending_down_rounded, 'Money Gap'),
                          _buildTabButton(2, Icons.radar_rounded, 'Niche Score'),
                          _buildTabButton(3, Icons.lightbulb_outline_rounded, 'Oportunidade'),
                          _buildTabButton(4, Icons.compare_arrows_rounded, 'Gap Analysis'),
                          _buildTabButton(5, Icons.hub_rounded, 'Conexões'),
                          _buildTabButton(6, Icons.account_tree_outlined, 'Solução'),
                          _buildTabButton(7, Icons.calculate_outlined, 'A conta'),
                          _buildTabButton(8, Icons.payments_outlined, 'Custos'),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Conteúdo da Aba Ativa
                  if (_selectedTab == 0)
                    _buildMarketDataTab()
                  else if (_selectedTab == 1)
                    _buildMoneyGapTab()
                  else if (_selectedTab == 2)
                    _buildNicheScoreTab()
                  else if (_selectedTab == 3)
                    _buildOpportunityTab()
                  else if (_selectedTab == 4)
                    _buildGapAnalysisTab()
                  else if (_selectedTab == 5)
                    NicheConnectionsTab(
                      nicheId: widget.initialNiche.id,
                      nicheName: _nameCtrl.text.trim().isNotEmpty
                          ? _nameCtrl.text.trim()
                          : widget.initialNiche.name,
                      infrastructureIds: _infrastructureIds,
                      onChanged: (ids) {
                        setState(() => _infrastructureIds = ids);
                        _scheduleAutoSave();
                      },
                      personaIds: _personaIds,
                      onPersonasChanged: (ids) {
                        setState(() => _personaIds = ids);
                        _scheduleAutoSave();
                      },
                    )
                  else if (_selectedTab == 6)
                    _buildSolutionTab()
                  else if (_selectedTab == 7)
                    _buildAccountTab()
                  else
                    _buildCostsTab(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 1: OPORTUNIDADE
  // ---------------------------------------------------------------------------
  Widget _buildOpportunityTab() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Bloco Topo: Copiar Perguntas de Oportunidade & Persona para IA ──
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF131A17),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFF34D399).withValues(alpha: 0.35),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF34D399).withValues(alpha: 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth > 700;

                final infoBlock = Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF34D399).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.lightbulb_outline_rounded, size: 18, color: Color(0xFF34D399)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ESTUDO DE OPORTUNIDADE & CRIAÇÃO DE PERSONA COM IA',
                            style: alnText(11.5, weight: FontWeight.w800, color: const Color(0xFF34D399)),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Copie os roteiros formatados para colar no mesmo chat de IA onde você já fez os passos anteriores.',
                            style: alnText(11, color: kAlnTextSec),
                          ),
                        ],
                      ),
                    ),
                  ],
                );

                final actions = Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: _copyOpportunityAiPrompt,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF059669),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      icon: const Icon(Icons.copy_rounded, size: 14),
                      label: const Text(
                        'Copiar Oportunidade',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: _copyPersonaAiPrompt,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFE11D48),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      icon: const Icon(Icons.person_add_alt_1_rounded, size: 15),
                      label: const Text(
                        'Copiar Prompt de Persona',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                );

                if (wide) {
                  return Row(
                    children: [
                      Expanded(child: infoBlock),
                      const SizedBox(width: 12),
                      actions,
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    infoBlock,
                    const SizedBox(height: 12),
                    actions,
                  ],
                );
              },
            ),
          ),

          _SectionCard(
            badge: 'CONTEXTO',
            title: 'POR QUE ESTE MERCADO? POR QUE AGORA?',
            subtitle:
                'A justificativa estratégica para atacar este nicho neste momento.',
            accentColor: const Color(0xFF34D399),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _whyMarketCtrl,
                  minLines: 2,
                  maxLines: 5,
                  style: alnText(13),
                  decoration: const InputDecoration(
                    labelText: 'Por que este mercado?',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _whyNowCtrl,
                  minLines: 2,
                  maxLines: 5,
                  style: alnText(13),
                  decoration: const InputDecoration(
                    labelText: 'Por que agora?',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          _SectionCard(
            badge: 'PERSONAS',
            title: 'QUEM DECIDE NESTE NICHO',
            subtitle:
                'Conecte personas existentes ou crie uma nova para este nicho.',
            accentColor: const Color(0xFFFDA4AF),
            trailing: OutlinedButton.icon(
              onPressed: _copyPersonaAiPrompt,
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFFFDA4AF), width: 1),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
              icon: const Icon(Icons.auto_awesome_rounded, size: 13, color: Color(0xFFFDA4AF)),
              label: const Text(
                'Copiar Prompt para IA',
                style: TextStyle(fontSize: 11, color: Color(0xFFFDA4AF), fontWeight: FontWeight.bold),
              ),
            ),
            child: NichePersonasSection(
              personaIds: _personaIds,
              onChanged: (ids) => setState(() => _personaIds = ids),
            ),
          ),
          const SizedBox(height: 16),

          _SectionCard(
            badge: 'INFRAESTRUTURAS',
            title: 'INFRAESTRUTURAS CONECTADAS AO NICHO',
            subtitle:
                'Conecte as stacks de IA e automações que operam neste nicho.',
            accentColor: const Color(0xFF38BDF8),
            child: NicheInfrastructuresSection(
              infrastructureIds: _infrastructureIds,
              onChanged: (ids) => setState(() => _infrastructureIds = ids),
            ),
          ),
          const SizedBox(height: 16),

          _SectionCard(
            badge: 'PARTE 1',
            title: 'A TESE DA OPORTUNIDADE',
            subtitle:
                'Por que este nicho precisa de infraestrutura de IA agora?',
            accentColor: const Color(0xFF38BDF8),
            child: TextField(
              controller: _thesisCtrl,
              maxLines: 3,
              style: alnText(13),
              decoration: const InputDecoration(
                labelText: 'A Tese da Oportunidade',
                hintText: 'Descreva a tese central de valor para este nicho...',
                border: OutlineInputBorder(),
              ),
            ),
          ),
          const SizedBox(height: 16),

          _SectionCard(
            badge: 'PARTE 2',
            title: 'ONDE O NEGÓCIO PERDE VALOR',
            subtitle:
                'Cada ponto mapeia o EFEITO NO NEGÓCIO, ONDE INVESTIGAR IA e o FOCO (◎).',
            accentColor: const Color(0xFFF59E0B),
            trailing: OutlinedButton.icon(
              onPressed: () => _addOrEditValueLoss(),
              icon: const Icon(Icons.add, size: 15),
              label: const Text('Adicionar ponto'),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_valueLosses.isEmpty)
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _addOrEditValueLoss(),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.02),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.add_circle_outline_rounded,
                            size: 18,
                            color: Color(0xFFFBBF24),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Nenhum ponto cadastrado. Clique aqui para mapear onde o negócio perde valor e definir o Foco (◎).',
                              style: alnText(12, color: kAlnTextSec),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                for (int i = 0; i < _valueLosses.length; i++) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _addOrEditValueLoss(
                      existing: _valueLosses[i],
                      index: i,
                    ),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F1117),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: kAlnBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFFF59E0B,
                                  ).withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '0${i + 1}',
                                  style: alnText(
                                    11,
                                    weight: FontWeight.w800,
                                    color: const Color(0xFFFBBF24),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _valueLosses[i].title,
                                  style: alnText(13.5, weight: FontWeight.w700),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  size: 16,
                                  color: kAlnTextSec,
                                ),
                                tooltip: 'Editar',
                                onPressed: () => _addOrEditValueLoss(
                                  existing: _valueLosses[i],
                                  index: i,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 16,
                                  color: Color(0xFFEF4444),
                                ),
                                tooltip: 'Remover',
                                onPressed: () =>
                                    setState(() => _valueLosses.removeAt(i)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final wide = constraints.maxWidth > 480;
                              final effectBox = Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFFEF4444,
                                  ).withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: const Color(
                                      0xFFEF4444,
                                    ).withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'EFEITO NO NEGÓCIO',
                                      style: alnText(
                                        10,
                                        weight: FontWeight.w800,
                                        color: const Color(0xFFF87171),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _valueLosses[i].businessEffect,
                                      style: alnText(12, color: Colors.white),
                                    ),
                                  ],
                                ),
                              );
                              final aiBox = Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF06B6D4,
                                  ).withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: const Color(
                                      0xFF06B6D4,
                                    ).withValues(alpha: 0.4),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'ONDE INVESTIGAR IA',
                                      style: alnText(
                                        10,
                                        weight: FontWeight.w800,
                                        color: const Color(0xFF22D3EE),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _valueLosses[i].aiInvestigation,
                                      style: alnText(12, color: Colors.white),
                                    ),
                                  ],
                                ),
                              );
                              if (wide) {
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: effectBox),
                                    const SizedBox(width: 10),
                                    Expanded(child: aiBox),
                                  ],
                                );
                              }
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  effectBox,
                                  const SizedBox(height: 8),
                                  aiBox,
                                ],
                              );
                            },
                          ),
                          // ── Campo de Foco (◎) ──
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(
                                0xFFF59E0B,
                              ).withValues(alpha: 0.09),
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                color: const Color(
                                  0xFFF59E0B,
                                ).withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _valueLosses[i].focus.trim().isNotEmpty
                                        ? formatFocusLabel(
                                            _valueLosses[i].focus,
                                          )
                                        : '◎ Definir foco (ex.: Margem de contribuição e esforço por oportunidade convertida)',
                                    style: alnText(
                                      11.5,
                                      weight:
                                          _valueLosses[i].focus.trim().isNotEmpty
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color:
                                          _valueLosses[i].focus.trim().isNotEmpty
                                          ? const Color(0xFFFBBF24)
                                          : kAlnTextSec,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          _SectionCard(
            badge: 'PARTE 3',
            title: 'QUEM PRECISA ENXERGAR ESSE VALOR',
            subtitle:
                'Decisores e operadores que precisam perceber o ganho direto.',
            accentColor: const Color(0xFF10B981),
            trailing: OutlinedButton.icon(
              onPressed: () => _addOrEditStakeholder(),
              icon: const Icon(Icons.person_add_alt_1_outlined, size: 15),
              label: const Text('Adicionar perfil'),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_stakeholders.isEmpty)
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _addOrEditStakeholder(),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.02),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFF10B981).withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.person_add_alt_1_outlined,
                            size: 18,
                            color: Color(0xFF34D399),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Nenhum perfil adicionado. Clique aqui para cadastrar quem precisa enxergar esse valor.',
                              style: alnText(12, color: kAlnTextSec),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                for (int i = 0; i < _stakeholders.length; i++)
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _addOrEditStakeholder(
                      existing: _stakeholders[i],
                      index: i,
                    ),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F1117),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: kAlnBorder),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.verified_user_outlined,
                            color: Color(0xFF10B981),
                            size: 19,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _stakeholders[i].role,
                                  style: alnText(13, weight: FontWeight.w700),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _stakeholders[i].perception,
                                  style: alnText(12, color: kAlnTextSec),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.edit_outlined,
                              size: 16,
                              color: kAlnTextSec,
                            ),
                            onPressed: () => _addOrEditStakeholder(
                              existing: _stakeholders[i],
                              index: i,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              size: 16,
                              color: Color(0xFFEF4444),
                            ),
                            onPressed: () =>
                                setState(() => _stakeholders.removeAt(i)),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 2: SOLUÇÃO
  // ---------------------------------------------------------------------------
  Widget _buildSolutionTab() {
    const kIndigo = Color(0xFF6366F1);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Bloco Topo: Copiar Solução para IA ──
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF141424),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: kIndigo.withValues(alpha: 0.35),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: kIndigo.withValues(alpha: 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth > 560;

                final infoBlock = Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: kIndigo.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.account_tree_outlined, size: 18, color: Color(0xFF818CF8)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'DESENHO DA SOLUÇÃO & FLUXO COM IA',
                            style: alnText(11.5, weight: FontWeight.w800, color: const Color(0xFF818CF8)),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Copie o roteiro da solução para gerar as 5 etapas operacionais, oferta e diagnóstico comercial no chat da IA.',
                            style: alnText(11, color: kAlnTextSec),
                          ),
                        ],
                      ),
                    ),
                  ],
                );

                final copyBtn = FilledButton.icon(
                  onPressed: _copySolutionAiPrompt,
                  style: FilledButton.styleFrom(
                    backgroundColor: kIndigo,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 15),
                  label: const Text(
                    'Copiar Perguntas para IA',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                );

                if (wide) {
                  return Row(
                    children: [
                      Expanded(child: infoBlock),
                      const SizedBox(width: 12),
                      copyBtn,
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    infoBlock,
                    const SizedBox(height: 10),
                    copyBtn,
                  ],
                );
              },
            ),
          ),

          _SectionCard(
            badge: 'FLUXO OPERACIONAL',
            title: 'UMA OPERAÇÃO, DO INÍCIO AO FIM',
            subtitle:
                '01 / CONTEXTO · 02 / QUALIFICAÇÃO · 03 / PRÓXIMO PASSO · 04 / ACOMPANHAMENTO · 05 / CONTINUIDADE',
            accentColor: const Color(0xFF6366F1),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (int i = 0; i < kDefaultOperationSteps.length; i++) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F1117),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFF6366F1).withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${kDefaultOperationSteps[i].code} / ${kDefaultOperationSteps[i].title}',
                          style: alnText(
                            12,
                            weight: FontWeight.w800,
                            color: const Color(0xFF818CF8),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _opStepCtrls[i],
                          maxLines: 2,
                          style: alnText(12.5),
                          decoration: InputDecoration(
                            hintText: kDefaultOperationSteps[i].description,
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── O QUE VOCÊ PODE VENDER (Campo principal + Recorte + Resultado) ──
          _SectionCard(
            badge: 'OFERTA DE ENTRADA & ESCALA',
            title: 'O QUE VOCÊ PODE VENDER',
            subtitle:
                'Defina a oferta principal para este nicho, o recorte inicial e o acompanhamento de resultado.',
            accentColor: const Color(0xFF10B981),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F1117),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFF10B981).withValues(alpha: 0.45),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'O QUE VOCÊ PODE VENDER',
                        style: alnText(
                          11,
                          weight: FontWeight.w800,
                          color: const Color(0xFF34D399),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _whatToSellCtrl,
                        maxLines: 3,
                        style: alnText(12.5),
                        decoration: const InputDecoration(
                          labelText: 'O QUE VOCÊ PODE VENDER',
                          hintText:
                              'Descreva o produto, serviço ou infraestrutura de IA que você pode vender para este nicho...',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth > 520;
                    final cutCard = Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F1117),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFF10B981).withValues(alpha: 0.4),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'COMECE COM UM RECORTE',
                            style: alnText(
                              11,
                              weight: FontWeight.w800,
                              color: const Color(0xFF34D399),
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _startWithCutCtrl,
                            maxLines: 3,
                            style: alnText(12.5),
                            decoration: const InputDecoration(
                              hintText:
                                  'Qual é o recorte inicial rápido de implementar e fácil de provar valor?',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ],
                      ),
                    );
                    final trackCard = Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F1117),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFF38BDF8).withValues(alpha: 0.4),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ACOMPANHE O RESULTADO',
                            style: alnText(
                              11,
                              weight: FontWeight.w800,
                              color: const Color(0xFF38BDF8),
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _trackResultCtrl,
                            maxLines: 3,
                            style: alnText(12.5),
                            decoration: const InputDecoration(
                              hintText:
                                  'Quais indicadores provam que a operação gerou caixa ou eficiência?',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ],
                      ),
                    );
                    if (wide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: cutCard),
                          const SizedBox(width: 10),
                          Expanded(child: trackCard),
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        cutCard,
                        const SizedBox(height: 10),
                        trackCard,
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          _SectionCard(
            badge: 'DIAGNÓSTICO COMERCIAL',
            title: 'LEVE ESTAS PERGUNTAS À PRIMEIRA CONVERSA',
            subtitle:
                'Perguntas para abrir a dor e levantar os números da operação na reunião.',
            accentColor: const Color(0xFFF59E0B),
            trailing: OutlinedButton.icon(
              onPressed: () => _addOrEditQuestion(),
              icon: const Icon(Icons.add_comment_outlined, size: 15),
              label: const Text('Adicionar pergunta'),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_questions.isEmpty)
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _addOrEditQuestion(),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.02),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.add_comment_outlined,
                            size: 18,
                            color: Color(0xFFFBBF24),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Nenhuma pergunta cadastrada. Clique aqui para adicionar perguntas para a 1ª conversa.',
                              style: alnText(12, color: kAlnTextSec),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                for (int i = 0; i < _questions.length; i++)
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () =>
                        _addOrEditQuestion(existing: _questions[i], index: i),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F1117),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: kAlnBorder),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: const Color(
                                0xFFF59E0B,
                              ).withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${i + 1}',
                              style: alnText(
                                11,
                                weight: FontWeight.w800,
                                color: const Color(0xFFFBBF24),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(_questions[i], style: alnText(12.5)),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.edit_outlined,
                              size: 16,
                              color: kAlnTextSec,
                            ),
                            onPressed: () => _addOrEditQuestion(
                              existing: _questions[i],
                              index: i,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              size: 16,
                              color: Color(0xFFEF4444),
                            ),
                            onPressed: () =>
                                setState(() => _questions.removeAt(i)),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 3: A CONTA (SIMULADOR DE OPORTUNIDADE + 01 IMPLANTAÇÃO + 02 RECORRÊNCIA)
  // ---------------------------------------------------------------------------
  Widget _buildAccountTab() {
    final account = _currentAccount();
    final additionalSales = account.additionalSalesPerMonth;
    final additionalContribution = account.additionalContributionPerMonth;
    const kEmerald = Color(0xFF10B981);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Bloco Topo: Copiar A Conta para IA ──
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF101B15),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: kEmerald.withValues(alpha: 0.35),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: kEmerald.withValues(alpha: 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth > 560;

                final infoBlock = Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: kEmerald.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.calculate_outlined, size: 18, color: Color(0xFF34D399)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SIMULADOR DE OPORTUNIDADE & ESCOPO COM IA',
                            style: alnText(11.5, weight: FontWeight.w800, color: const Color(0xFF34D399)),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Copie as perguntas para estimar volume mensal, conversão, margem e os escopos de implantação e recorrência.',
                            style: alnText(11, color: kAlnTextSec),
                          ),
                        ],
                      ),
                    ),
                  ],
                );

                final copyBtn = FilledButton.icon(
                  onPressed: _copyAccountAiPrompt,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF059669),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 15),
                  label: const Text(
                    'Copiar Perguntas para IA',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                );

                if (wide) {
                  return Row(
                    children: [
                      Expanded(child: infoBlock),
                      const SizedBox(width: 12),
                      copyBtn,
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    infoBlock,
                    const SizedBox(height: 10),
                    copyBtn,
                  ],
                );
              },
            ),
          ),

          _SectionCard(
            badge: 'SIMULADOR DE OPORTUNIDADE',
            title: kOpportunitySimulatorTitle,
            subtitle: kOpportunitySimulatorSubtitle,
            accentColor: const Color(0xFF10B981),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth > 540;
                    final f1 = TextField(
                      controller: _oppMonthCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      style: alnText(14, weight: FontWeight.w700),
                      decoration: const InputDecoration(
                        labelText: 'Oportunidades por mês',
                        hintText: 'Ex.: 200',
                        border: OutlineInputBorder(),
                      ),
                    );
                    final f2 = TextField(
                      controller: _convImpCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      style: alnText(14, weight: FontWeight.w700),
                      decoration: const InputDecoration(
                        labelText: 'Melhora na conversão (%)',
                        suffixText: '%',
                        hintText: 'Ex.: 5',
                        border: OutlineInputBorder(),
                      ),
                    );
                    final f3 = TextField(
                      controller: _marginSaleCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      style: alnText(14, weight: FontWeight.w700),
                      decoration: const InputDecoration(
                        labelText: 'Margem de contribuição por venda (R\$)',
                        prefixText: 'R\$ ',
                        hintText: 'Ex.: 500',
                        border: OutlineInputBorder(),
                      ),
                    );

                    if (wide) {
                      return Row(
                        children: [
                          Expanded(child: f1),
                          const SizedBox(width: 10),
                          Expanded(child: f2),
                          const SizedBox(width: 10),
                          Expanded(child: f3),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        f1,
                        const SizedBox(height: 10),
                        f2,
                        const SizedBox(height: 10),
                        f3,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),

                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFF10B981).withValues(alpha: 0.18),
                        const Color(0xFF06B6D4).withValues(alpha: 0.12),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFF10B981).withValues(alpha: 0.5),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'CONTRIBUIÇÃO ADICIONAL / MÊS',
                        style: alnText(
                          11,
                          weight: FontWeight.w800,
                          color: const Color(0xFF34D399),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.end,
                        spacing: 12,
                        runSpacing: 6,
                        children: [
                          Text(
                            '${formatBrlCurrency(additionalContribution)} / mês',
                            style: alnText(
                              26,
                              weight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.3),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '+${additionalSales.toStringAsFixed(additionalSales % 1 == 0 ? 0 : 1)} vendas adicionais / mês',
                              style: alnText(
                                12,
                                weight: FontWeight.w700,
                                color: const Color(0xFF6EE7B7),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F1117),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: kAlnBorder),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 16,
                        color: kAlnTextSec,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          kOpportunitySimulatorDisclaimer,
                          style: alnText(11, color: kAlnTextSec),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth > 520;
              final implBox = _SectionCard(
                badge: 'ETAPA 01',
                title: '01 / IMPLANTAÇÃO',
                subtitle:
                    'Mapear o processo, conectar os canais e colocar o fluxo em operação.',
                accentColor: const Color(0xFF38BDF8),
                child: TextField(
                  controller: _implCtrl,
                  maxLines: 3,
                  style: alnText(12.5),
                  decoration: const InputDecoration(
                    labelText: 'Escopo de Implantação',
                    hintText: kDefaultImplementationText,
                    border: OutlineInputBorder(),
                  ),
                ),
              );
              final recBox = _SectionCard(
                badge: 'ETAPA 02',
                title: '02 / RECORRÊNCIA',
                subtitle:
                    'Acompanhar o resultado, manter integrações e melhorar a operação.',
                accentColor: const Color(0xFF818CF8),
                child: TextField(
                  controller: _recCtrl,
                  maxLines: 3,
                  style: alnText(12.5),
                  decoration: const InputDecoration(
                    labelText: 'Escopo de Recorrência',
                    hintText: kDefaultRecurrenceText,
                    border: OutlineInputBorder(),
                  ),
                ),
              );
              if (wide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: implBox),
                    const SizedBox(width: 12),
                    Expanded(child: recBox),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  implBox,
                  const SizedBox(height: 12),
                  recBox,
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 4: MARKET DATA (CRITÉRIOS QUANTITATIVOS DO NICHO)
  // ---------------------------------------------------------------------------
  Widget _buildMarketDataTab() {
    const kCyan = Color(0xFF22D3EE);

    Widget buildScoreSelector({
      required String label,
      required TextEditingController controller,
      String? hint,
    }) {
      final currentScore = controller.text.trim();

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF0F1117),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: kAlnBorder),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: alnText(13, weight: FontWeight.w700, color: Colors.white),
              ),
            ),
            // Caixas de seleção 1 a 5
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (int score = 1; score <= 5; score++) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () {
                      setState(() {
                        controller.text = score.toString();
                      });
                    },
                    child: Container(
                      width: 32,
                      height: 32,
                      margin: const EdgeInsets.only(left: 6),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: currentScore == score.toString()
                            ? kCyan.withValues(alpha: 0.25)
                            : const Color(0xFF161922),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: currentScore == score.toString()
                              ? kCyan
                              : const Color(0xFF2E3244),
                          width: currentScore == score.toString() ? 1.5 : 1,
                        ),
                      ),
                      child: Text(
                        score.toString(),
                        style: alnText(
                          12.5,
                          weight: FontWeight.w800,
                          color: currentScore == score.toString()
                              ? kCyan
                              : kAlnTextSec,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Bloco 0: Filtro de Cidade/Região & Prompt para IA ──
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF131722),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: kCyan.withValues(alpha: 0.35),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: kCyan.withValues(alpha: 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: kCyan.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.location_on_outlined, size: 16, color: kCyan),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'FILTRO DE CIDADE & PESQUISA COM IA',
                            style: alnText(11, weight: FontWeight.w800, color: kCyan),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Defina o município ou microrregião e copie as perguntas formatadas para qualquer IA (ChatGPT, Claude, Gemini).',
                            style: alnText(11, color: kAlnTextSec),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth > 520;
                    final cityField = TextField(
                      controller: _cidadeFocoCtrl,
                      style: alnText(13.5, weight: FontWeight.w700),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: 'Cidade / Região de Foco',
                        hintText: 'Ex.: Itapipoca - CE',
                        prefixIcon: const Icon(Icons.location_city_rounded, size: 16, color: kCyan),
                        border: const OutlineInputBorder(),
                        isDense: true,
                        suffixIcon: _cidadeFocoCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 16),
                                onPressed: () => setState(() => _cidadeFocoCtrl.clear()),
                              )
                            : null,
                      ),
                    );

                    final copyButton = FilledButton.icon(
                      onPressed: _copyAiResearchPrompt,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF6366F1),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      icon: const Icon(Icons.auto_awesome_rounded, size: 16, color: Color(0xFFFDE047)),
                      label: const Text(
                        'Copiar Perguntas para IA',
                        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                      ),
                    );

                    if (wide) {
                      return Row(
                        children: [
                          Expanded(flex: 3, child: cityField),
                          const SizedBox(width: 10),
                          copyButton,
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        cityField,
                        const SizedBox(height: 10),
                        copyButton,
                      ],
                    );
                  },
                ),
              ],
            ),
          ),

          _SectionCard(
            badge: 'MARKET DATA',
            title: 'DADOS DE MERCADO & TAMANHO DO NICHO',
            subtitle:
                'Métricas macroeconômicas e quantitativas para comparar a viabilidade deste nicho.',
            accentColor: kCyan,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Helper local para cards de faixa métrica ──
                Builder(
                  builder: (context) {
                    Widget buildMetricRangeCard({
                      required String label,
                      required String subtitle,
                      required TextEditingController minCtrl,
                      required TextEditingController maxCtrl,
                      required String minHint,
                      required String maxHint,
                      String? prefix,
                      String? suffix,
                      bool digitsOnly = true,
                      bool formatThousands = false,
                      IconData icon = Icons.tune_rounded,
                    }) {
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF161822).withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFF2E3346).withValues(alpha: 0.5)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(icon, size: 14, color: kCyan),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    label,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Text(
                                  '(Faixa)',
                                  style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                                ),
                              ],
                            ),
                            if (subtitle.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                subtitle,
                                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: minCtrl,
                                    style: alnText(13),
                                    keyboardType: digitsOnly
                                        ? TextInputType.number
                                        : const TextInputType.numberWithOptions(decimal: true),
                                    inputFormatters: [
                                      if (formatThousands)
                                        ThousandsSeparatorInputFormatter()
                                      else if (digitsOnly)
                                        FilteringTextInputFormatter.digitsOnly
                                      else
                                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                                    ],
                                    decoration: InputDecoration(
                                      labelText: 'De (mínimo)',
                                      hintText: minHint,
                                      prefixText: prefix,
                                      prefixStyle: const TextStyle(color: kCyan, fontWeight: FontWeight.bold),
                                      suffixText: suffix,
                                      suffixStyle: const TextStyle(color: kCyan, fontWeight: FontWeight.bold),
                                      border: const OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextField(
                                    controller: maxCtrl,
                                    style: alnText(13),
                                    keyboardType: digitsOnly
                                        ? TextInputType.number
                                        : const TextInputType.numberWithOptions(decimal: true),
                                    inputFormatters: [
                                      if (formatThousands)
                                        ThousandsSeparatorInputFormatter()
                                      else if (digitsOnly)
                                        FilteringTextInputFormatter.digitsOnly
                                      else
                                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                                    ],
                                    decoration: InputDecoration(
                                      labelText: 'Até (máximo)',
                                      hintText: maxHint,
                                      prefixText: prefix,
                                      prefixStyle: const TextStyle(color: kCyan, fontWeight: FontWeight.bold),
                                      suffixText: suffix,
                                      suffixStyle: const TextStyle(color: kCyan, fontWeight: FontWeight.bold),
                                      border: const OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // ── Linha 1: N° de Negócios e Crescimento Anual (Ambos em Faixa) ──
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final wide = constraints.maxWidth > 580;
                            final negociosFaixa = buildMetricRangeCard(
                              label: 'N° de negócios',
                              subtitle: 'Quantidade de empresas no setor / região',
                              minCtrl: _numEmpresasMinCtrl,
                              maxCtrl: _numEmpresasMaxCtrl,
                              minHint: 'Ex.: 25',
                              maxHint: 'Ex.: 40',
                              digitsOnly: true,
                              formatThousands: true,
                              icon: Icons.storefront_rounded,
                            );
                            final crescimentoFaixa = buildMetricRangeCard(
                              label: 'Crescimento Anual',
                              subtitle: 'Taxa média estimada (% a.a.)',
                              minCtrl: _crescimentoMinCtrl,
                              maxCtrl: _crescimentoMaxCtrl,
                              minHint: 'Ex.: 6',
                              maxHint: 'Ex.: 12',
                              suffix: '%',
                              digitsOnly: false,
                              formatThousands: false,
                              icon: Icons.trending_up_rounded,
                            );

                            if (wide) {
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: negociosFaixa),
                                  const SizedBox(width: 12),
                                  Expanded(child: crescimentoFaixa),
                                ],
                              );
                            }
                            return Column(
                              children: [
                                negociosFaixa,
                                const SizedBox(height: 12),
                                crescimentoFaixa,
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 12),

                        // ── Linha 2: Capacidade Máxima e Receita Anual (Ambos em Faixa) ──
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final wide = constraints.maxWidth > 580;
                            final capacidadeFaixa = buildMetricRangeCard(
                              label: 'Capacidade Máxima',
                              subtitle: 'Atendimentos/clientes suportados por mês',
                              minCtrl: _capacidadeMinCtrl,
                              maxCtrl: _capacidadeMaxCtrl,
                              minHint: 'Ex.: 80',
                              maxHint: 'Ex.: 150',
                              digitsOnly: true,
                              formatThousands: true,
                              icon: Icons.groups_rounded,
                            );
                            final receitaFaixa = buildMetricRangeCard(
                              label: 'Receita Anual',
                              subtitle: 'Faturamento anual típico (só números)',
                              minCtrl: _receitaMinCtrl,
                              maxCtrl: _receitaMaxCtrl,
                              minHint: 'Ex.: 360.000',
                              maxHint: 'Ex.: 1.200.000',
                              prefix: r'R$ ',
                              digitsOnly: true,
                              formatThousands: true,
                              icon: Icons.monetization_on_rounded,
                            );

                            if (wide) {
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: capacidadeFaixa),
                                  const SizedBox(width: 12),
                                  Expanded(child: receitaFaixa),
                                ],
                              );
                            }
                            return Column(
                              children: [
                                capacidadeFaixa,
                                const SizedBox(height: 12),
                                receitaFaixa,
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 12),

                        // ── Linha 3: LTV Estimado (Faixa) ──
                        buildMetricRangeCard(
                          label: 'LTV estimado',
                          subtitle: 'Valor gerado por cliente ao longo da retenção (só números)',
                          minCtrl: _ltvMinCtrl,
                          maxCtrl: _ltvMaxCtrl,
                          minHint: 'Ex.: 3.000',
                          maxHint: 'Ex.: 8.000',
                          prefix: r'R$ ',
                          digitsOnly: true,
                          formatThousands: true,
                          icon: Icons.all_inclusive_rounded,
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 14),
                const SizedBox(height: 14),

                // ── Bloco 3: Ticket Médio com suporte a adicionar múltiplos ──
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF161822).withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF2E3346).withValues(alpha: 0.5)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.receipt_long_rounded, size: 15, color: kCyan),
                          const SizedBox(width: 6),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Ticket médio',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                                Text(
                                  'Cadastre os diferentes tickets e serviços do nicho (ex.: avaliação, serviço principal, recorrência)',
                                  style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                                ),
                              ],
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () {
                              final item = _TicketItemControllers();
                              item.labelCtrl.addListener(_scheduleAutoSave);
                              item.minCtrl.addListener(_scheduleAutoSave);
                              item.maxCtrl.addListener(_scheduleAutoSave);
                              setState(() {
                                _ticketCtrls.add(item);
                              });
                              _scheduleAutoSave();
                            },
                            icon: const Icon(Icons.add_rounded, size: 14, color: kCyan),
                            label: const Text(
                              'Adicionar Ticket',
                              style: TextStyle(fontSize: 11, color: kCyan, fontWeight: FontWeight.bold),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Color(0xFF22D3EE), width: 1),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (_ticketCtrls.isEmpty) ...[
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: TextButton.icon(
                              onPressed: () {
                                final item = _TicketItemControllers();
                                item.labelCtrl.addListener(_scheduleAutoSave);
                                item.minCtrl.addListener(_scheduleAutoSave);
                                item.maxCtrl.addListener(_scheduleAutoSave);
                                setState(() {
                                  _ticketCtrls.add(item);
                                });
                                _scheduleAutoSave();
                              },
                              icon: const Icon(Icons.add_circle_outline_rounded, color: kCyan, size: 16),
                              label: const Text(
                                'Nenhum ticket adicionado. Clique para adicionar.',
                                style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                              ),
                            ),
                          ),
                        ),
                      ] else ...[
                        for (int i = 0; i < _ticketCtrls.length; i++) ...[
                          if (i > 0) const SizedBox(height: 10),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final wide = constraints.maxWidth > 580;

                              final labelField = TextField(
                                controller: _ticketCtrls[i].labelCtrl,
                                style: alnText(12),
                                decoration: InputDecoration(
                                  labelText: 'Serviço / Produto #${i + 1}',
                                  hintText: i == 0
                                      ? 'Ex.: Avaliação'
                                      : (i == 1 ? 'Ex.: Serviço Principal' : 'Ex.: Recorrência'),
                                  border: const OutlineInputBorder(),
                                  isDense: true,
                                ),
                              );

                              final typeDropdown = Container(
                                height: 42,
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF161922),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFF2E3244)),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: _ticketCtrls[i].type,
                                    dropdownColor: const Color(0xFF161922),
                                    style: alnText(12, color: Colors.white, weight: FontWeight.w700),
                                    icon: const Icon(Icons.arrow_drop_down, color: kCyan, size: 18),
                                    items: const [
                                      DropdownMenuItem(value: 'Único', child: Text('Único')),
                                      DropdownMenuItem(value: 'Mensal', child: Text('Mensal')),
                                      DropdownMenuItem(value: 'Anual', child: Text('Anual')),
                                    ],
                                    onChanged: (val) {
                                      if (val != null) {
                                        setState(() {
                                          _ticketCtrls[i].type = val;
                                        });
                                        _scheduleAutoSave();
                                      }
                                    },
                                  ),
                                ),
                              );

                              final minField = TextField(
                                controller: _ticketCtrls[i].minCtrl,
                                keyboardType: TextInputType.number,
                                inputFormatters: [ThousandsSeparatorInputFormatter()],
                                style: alnText(12),
                                decoration: const InputDecoration(
                                  labelText: 'De',
                                  hintText: '150',
                                  prefixText: r'R$ ',
                                  prefixStyle: TextStyle(color: kCyan, fontWeight: FontWeight.bold),
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              );

                              final maxField = TextField(
                                controller: _ticketCtrls[i].maxCtrl,
                                keyboardType: TextInputType.number,
                                inputFormatters: [ThousandsSeparatorInputFormatter()],
                                style: alnText(12),
                                decoration: const InputDecoration(
                                  labelText: 'Até',
                                  hintText: '350',
                                  prefixText: r'R$ ',
                                  prefixStyle: TextStyle(color: kCyan, fontWeight: FontWeight.bold),
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                              );

                              final deleteButton = IconButton(
                                icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFEF4444)),
                                tooltip: 'Remover ticket',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                onPressed: () {
                                  setState(() {
                                    final removed = _ticketCtrls.removeAt(i);
                                    removed.dispose();
                                  });
                                  _scheduleAutoSave();
                                },
                              );

                              if (wide) {
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Expanded(flex: 3, child: labelField),
                                    const SizedBox(width: 8),
                                    typeDropdown,
                                    const SizedBox(width: 8),
                                    Expanded(flex: 2, child: minField),
                                    const SizedBox(width: 6),
                                    Expanded(flex: 2, child: maxField),
                                    const SizedBox(width: 4),
                                    deleteButton,
                                  ],
                                );
                              }
                              return Column(
                                children: [
                                  Row(
                                    children: [
                                      Expanded(child: labelField),
                                      const SizedBox(width: 8),
                                      typeDropdown,
                                      const SizedBox(width: 4),
                                      deleteButton,
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Expanded(child: minField),
                                      const SizedBox(width: 8),
                                      Expanded(child: maxField),
                                    ],
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── Bloco 3: Atratividade & Facilidade de Aquisição ──
          _SectionCard(
            badge: 'SCORE DE ATRATIVIDADE',
            title: 'FACILIDADE DE ACESSO & POTENCIAL',
            subtitle:
                'Avalie de 1 a 5 para priorizar onde a aquisição de clientes é mais rápida e lucrativa.',
            accentColor: const Color(0xFFF59E0B),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                buildScoreSelector(
                  label: 'Facilidade de encontrar decisores',
                  controller: _facilidadeEncontrarCtrl,
                  hint: 'Ex.: 5 (Instagram ativo, Google Maps e secretária no WhatsApp)',
                ),
                const SizedBox(height: 10),
                buildScoreSelector(
                  label: 'Facilidade de adquirir reuniões',
                  controller: _facilidadeReunioesCtrl,
                  hint: 'Ex.: 4 (Dor latente de no-show e perda de orçamentos)',
                ),
                const SizedBox(height: 10),
                buildScoreSelector(
                  label: 'Potencial econômico geral',
                  controller: _potencialEconomicoCtrl,
                  hint: 'Ex.: 5 (Capacidade real de investir em crescimento)',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 5: MONEY GAP (MAPEAMENTO DO VAZAMENTO FINANCEIRO E OPERACIONAL)
  // ---------------------------------------------------------------------------
  Widget _buildMoneyGapTab() {
    const kRose = Color(0xFFF43F5E);

    Widget buildMoneyGapField({
      required int number,
      required String question,
      required TextEditingController controller,
      required String hint,
    }) {
      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF0F1117),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: controller.text.trim().isNotEmpty
                ? kRose.withValues(alpha: 0.5)
                : kAlnBorder,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: kRose.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: kRose.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    '$number',
                    style: alnText(
                      11,
                      weight: FontWeight.w800,
                      color: kRose,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    question,
                    style: alnText(
                      13,
                      weight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              maxLines: 3,
              style: alnText(12.5),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: hint,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Bloco Topo: Copiar Perguntas de Lacuna de Dinheiro para IA ──
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF16131B),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: kRose.withValues(alpha: 0.35),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: kRose.withValues(alpha: 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth > 560;

                final infoBlock = Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: kRose.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.auto_awesome_rounded, size: 18, color: Color(0xFFFB7185)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PESQUISA DA LACUNA DE DINHEIRO COM IA',
                            style: alnText(11.5, weight: FontWeight.w800, color: const Color(0xFFFB7185)),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Copie as 7 perguntas de vazamento financeiro para colar no mesmo chat de IA onde você enviou os dados de mercado.',
                            style: alnText(11, color: kAlnTextSec),
                          ),
                        ],
                      ),
                    ),
                  ],
                );

                final copyBtn = FilledButton.icon(
                  onPressed: _copyMoneyGapAiPrompt,
                  style: FilledButton.styleFrom(
                    backgroundColor: kRose,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 15),
                  label: const Text(
                    'Copiar Perguntas para IA',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                );

                if (wide) {
                  return Row(
                    children: [
                      Expanded(child: infoBlock),
                      const SizedBox(width: 12),
                      copyBtn,
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    infoBlock,
                    const SizedBox(height: 10),
                    copyBtn,
                  ],
                );
              },
            ),
          ),

          _SectionCard(
            badge: 'LACUNA DE DINHEIRO',
            title: 'LACUNA DE DINHEIRO (ONDE O CAPITAL ESCAPA)',
            subtitle:
                'Mapeamento dos 7 gargalos críticos onde o negócio perde margem, tempo e vendas antes da IA.',
            accentColor: kRose,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                buildMoneyGapField(
                  number: 1,
                  question: 'Onde o dinheiro está sendo perdido?',
                  controller: _ondeDinheiroPerdidoCtrl,
                  hint:
                      'Ex.: Em orçamentos que esfriam sem follow-up, no-show de pacientes na agenda e horas gastas da equipe com digitação repetitiva...',
                ),
                buildMoneyGapField(
                  number: 2,
                  question: 'Como esses negócios geram clientes hoje?',
                  controller: _comoGeramClientesHojeCtrl,
                  hint:
                      'Ex.: Indicação boca a boca, anúncios no Instagram/Google que mandam para o WhatsApp e secretária respondendo com demora...',
                ),
                buildMoneyGapField(
                  number: 3,
                  question: 'Onde existe perda de oportunidade?',
                  controller: _ondePerdaOportunidadeCtrl,
                  hint:
                      'Ex.: Contatos que chegam à noite ou fins de semana e não são respondidos na hora, ou orçamentos enviados em PDF sem condução ativa...',
                ),
                buildMoneyGapField(
                  number: 4,
                  question: 'O que ainda depende de processos manuais?',
                  controller: _oQueDependeManualCtrl,
                  hint:
                      'Ex.: Cobrança manual no WhatsApp para confirmar consultas, preenchimento de planilhas, reagendamento de cancelamentos...',
                ),
                buildMoneyGapField(
                  number: 5,
                  question: 'Onde leads, vendas ou receita escapam?',
                  controller: _ondeLeadsReceitaEscapamCtrl,
                  hint:
                      'Ex.: No intervalo entre a demonstração de interesse e o agendamento; pacientes que não realizam a 2ª etapa do tratamento...',
                ),
                buildMoneyGapField(
                  number: 6,
                  question: 'Qual problema aparece repetidamente?',
                  controller: _problemaApareceRepetidamenteCtrl,
                  hint:
                      'Ex.: "A secretária não dá conta de responder todo mundo", "O paciente fala que vai ver com o marido/esposa e some"...',
                ),
                buildMoneyGapField(
                  number: 7,
                  question: 'Qual desses problemas parece mais caro para o negócio?',
                  controller: _problemaMaisCaroCtrl,
                  hint:
                      'Ex.: O no-show e o abandono de tratamentos de alto ticket (R\$ 2.500+), pois a cadeira ociosa tem custo fixo e a margem é drenada...',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 2: PONTUAÇÃO DE NICHO (AVALIAÇÃO DE 1 A 5 COM RADAR CHART)
  // ---------------------------------------------------------------------------
  Widget _buildNicheScoreTab() {
    const kIndigo = Color(0xFF6366F1);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Bloco Topo: Copiar Perguntas de Pontuação de Nicho para IA ──
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF141624),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: kIndigo.withValues(alpha: 0.35),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: kIndigo.withValues(alpha: 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth > 560;

                final infoBlock = Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: kIndigo.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.radar_rounded, size: 18, color: Color(0xFF818CF8)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PESQUISA DA PONTUAÇÃO DE NICHO COM IA',
                            style: alnText(11.5, weight: FontWeight.w800, color: const Color(0xFF818CF8)),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Copie os 10 critérios para colar no mesmo chat de IA e receber as notas de 1 a 5 recomendadas.',
                            style: alnText(11, color: kAlnTextSec),
                          ),
                        ],
                      ),
                    ),
                  ],
                );

                final copyBtn = FilledButton.icon(
                  onPressed: _copyNicheScoreAiPrompt,
                  style: FilledButton.styleFrom(
                    backgroundColor: kIndigo,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 15),
                  label: const Text(
                    'Copiar Perguntas para IA',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                );

                if (wide) {
                  return Row(
                    children: [
                      Expanded(child: infoBlock),
                      const SizedBox(width: 12),
                      copyBtn,
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    infoBlock,
                    const SizedBox(height: 10),
                    copyBtn,
                  ],
                );
              },
            ),
          ),

          NicheScoreTabView(
            nicheName: _nameCtrl.text,
            score: _score,
            onScoreChanged: (updated) {
              setState(() => _score = updated);
              _scheduleAutoSave();
            },
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // TAB 4: ANÁLISE DE LACUNAS (GAP ANALYSIS)
  // ---------------------------------------------------------------------------
  Widget _buildGapAnalysisTab() {
    const kCyanAccent = Color(0xFF06B6D4);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Bloco Topo: Copiar Perguntas de Análise de Lacunas para IA ──
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF101920),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: kCyanAccent.withValues(alpha: 0.35),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: kCyanAccent.withValues(alpha: 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth > 560;

                final infoBlock = Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: kCyanAccent.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.compare_arrows_rounded, size: 18, color: Color(0xFF22D3EE)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PESQUISA DA ANÁLISE DE LACUNAS COM IA',
                            style: alnText(11.5, weight: FontWeight.w800, color: const Color(0xFF22D3EE)),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Copie os 4 blocos de perguntas (Problema #1, Old Way, Cadeia de Consequências e Provas) para colar no chat da IA.',
                            style: alnText(11, color: kAlnTextSec),
                          ),
                        ],
                      ),
                    ),
                  ],
                );

                final copyBtn = FilledButton.icon(
                  onPressed: _copyGapAnalysisAiPrompt,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0891B2),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 15),
                  label: const Text(
                    'Copiar Perguntas para IA',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                );

                if (wide) {
                  return Row(
                    children: [
                      Expanded(child: infoBlock),
                      const SizedBox(width: 12),
                      copyBtn,
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    infoBlock,
                    const SizedBox(height: 10),
                    copyBtn,
                  ],
                );
              },
            ),
          ),

          NicheGapAnalysisTab(
            key: const ValueKey('niche_gap_tab'),
            initial: _gap,
            onChanged: (v) {
              _gap = v;
              _scheduleAutoSave();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCostsTab() {
    const kAmber = Color(0xFFF59E0B);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Bloco Topo: Copiar Perguntas de Custos para IA ──
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF1B1711),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: kAmber.withValues(alpha: 0.35),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: kAmber.withValues(alpha: 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth > 560;

                final infoBlock = Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: kAmber.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.payments_outlined, size: 18, color: Color(0xFFFBBF24)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ESTRUTURA DE CUSTOS DO NICHO COM IA',
                            style: alnText(11.5, weight: FontWeight.w800, color: const Color(0xFFFBBF24)),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Copie o roteiro de custos operacionais (equipe, aluguel, equipamentos e marketing) para colar no chat da IA.',
                            style: alnText(11, color: kAlnTextSec),
                          ),
                        ],
                      ),
                    ),
                  ],
                );

                final copyBtn = FilledButton.icon(
                  onPressed: _copyCostsAiPrompt,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFD97706),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 15),
                  label: const Text(
                    'Copiar Perguntas para IA',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                );

                if (wide) {
                  return Row(
                    children: [
                      Expanded(child: infoBlock),
                      const SizedBox(width: 12),
                      copyBtn,
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    infoBlock,
                    const SizedBox(height: 10),
                    copyBtn,
                  ],
                );
              },
            ),
          ),

          NicheCostsTab(
            costs: _costs,
            onChanged: (v) {
              setState(() => _costs = v);
              _scheduleAutoSave();
            },
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String badge;
  final String title;
  final String subtitle;
  final Color accentColor;
  final Widget child;
  final Widget? trailing;

  const _SectionCard({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.accentColor,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accentColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        badge,
                        style: alnText(
                          10,
                          weight: FontWeight.w800,
                          color: accentColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      title,
                      style: alnText(
                        14,
                        weight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(subtitle, style: alnText(11.5, color: kAlnTextSec)),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 10),
                trailing!,
              ],
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
