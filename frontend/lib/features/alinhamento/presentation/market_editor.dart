import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../data/business_market.dart';
import '../data/company_map.dart';
import 'alinhamento_theme.dart';
import 'assistente_bot.dart' show abrirAssistente;
import 'business_widgets.dart';
import 'company_text_form.dart';
import 'market_niche_view.dart';

Future<void> editBusinessMarket(
  BuildContext context, [
  CompanyRow row = const {},
]) => showDialog(
  context: context,
  barrierDismissible: false,
  builder: (_) => MarketEditor(row: row),
);

class MarketEditor extends ConsumerStatefulWidget {
  final CompanyRow row;
  const MarketEditor({super.key, required this.row});
  @override
  ConsumerState<MarketEditor> createState() => _MarketEditorState();
}

class _MarketEditorState extends ConsumerState<MarketEditor> {
  late final controllers = companyControllers(marketFieldLabels, {
    ...companyRow(widget.row['details']),
    'name': widget.row['name'],
  });
  late String status = '${widget.row['status'] ?? 'ativo'}';
  late MarketStructuredData structured;
  late final String initial;
  bool busy = false, allowClose = false;
  String? error;

  String snapshot() => jsonEncode([
    companyControllerValues(controllers),
    status,
    structured.toDetailsFields(),
  ]);

  String _normalizeSimNao(String? val) {
    if (val == null || val.trim().isEmpty) return 'Sim';
    final v = val.trim().toLowerCase();
    if (v == 'não' || v == 'nao' || v == 'n' || v == 'false') return 'Não';
    return 'Sim';
  }

  int _parseDdraScore(String? val) {
    if (val == null) return 0;
    final n = int.tryParse(val.trim());
    return (n != null && n >= 1 && n <= 5) ? n : 0;
  }

  @override
  void initState() {
    super.initState();
    for (final key in marketCriteriaLabels.keys) {
      if (controllers[key] != null) {
        controllers[key]!.text = _normalizeSimNao(controllers[key]!.text);
      }
    }
    structured = MarketStructuredData.fromDetails(companyRow(widget.row['details']));
    initial = snapshot();
  }

  @override
  void dispose() {
    for (final controller in controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> close({bool saved = false}) async {
    if (busy) return;
    if (!saved &&
        snapshot() != initial &&
        !await confirmCompanyDiscard(context)) {
      return;
    }
    if (!mounted) return;
    setState(() => allowClose = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.pop(context);
    });
  }

  Future<void> save() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final values = <String, String>{
        ...companyControllerValues(controllers),
        ...structured.toDetailsFields(),
      };
      await ref.read(marketRepositoryProvider).save({
        ...widget.row,
        'revision': widget.row['revision'] ?? 0,
        'name': values['name'],
        'details': values,
        'status': status,
      });
      ref.invalidate(businessMarketsProvider);
      if (mounted) {
        setState(() => busy = false);
        await close(saved: true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = '$e';
        });
      }
    }
  }

  Future<void> _addSectorStatDialog() async {
    final valCtrl = TextEditingController();
    final labelCtrl = TextEditingController();
    final added = await showDialog<MarketSectorStat>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Adicionar contexto do setor', style: alnText(15, weight: FontWeight.w700)),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: valCtrl,
                decoration: const InputDecoration(
                  labelText: 'Número / Indicador (Ex.: +500 mil, 30%)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: labelCtrl,
                decoration: const InputDecoration(
                  labelText: 'Descrição (Ex.: clínicas e consultórios)',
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
              if (valCtrl.text.trim().isEmpty || labelCtrl.text.trim().isEmpty) return;
              Navigator.pop(
                ctx,
                MarketSectorStat(
                  value: valCtrl.text.trim(),
                  label: labelCtrl.text.trim(),
                ),
              );
            },
            child: const Text('Adicionar'),
          ),
        ],
      ),
    );
    if (added != null && mounted) {
      setState(() {
        structured = structured.copyWith(
          sectorContext: [...structured.sectorContext, added],
        );
      });
    }
  }

  Future<void> _addStageItemDialog(MarketValueChainStage stage) async {
    final ctrl = TextEditingController();
    final added = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Adicionar em ${stage.title}', style: alnText(15, weight: FontWeight.w700)),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: TextField(
            controller: ctrl,
            decoration: InputDecoration(
              labelText: 'Item para ${stage.title} (separe múltiplos por · ou vírgula)',
              hintText: stage.joinedItems,
              border: const OutlineInputBorder(),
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
              if (ctrl.text.trim().isEmpty) return;
              Navigator.pop(ctx, ctrl.text.trim());
            },
            child: const Text('Adicionar'),
          ),
        ],
      ),
    );
    if (added != null && mounted) {
      final parts = added
          .split(RegExp(r'[·,;]+'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      setState(() {
        structured = structured.copyWith(
          valueChain: structured.valueChain.map((s) {
            if (s.key == stage.key) {
              return s.copyWith(items: [...s.items, ...parts]);
            }
            return s;
          }).toList(),
        );
      });
    }
  }

  Future<void> _openNicheEditor({MarketNiche? existing, int? index, int tabIndex = 0}) async {
    final result = await showMarketNicheEditorModal(
      context,
      initialNiche: existing,
      initialTabIndex: tabIndex,
    );
    if (result != null && mounted) {
      setState(() {
        final next = [...structured.niches];
        if (index != null && index >= 0 && index < next.length) {
          next[index] = result;
        } else {
          next.add(result);
        }
        structured = structured.copyWith(niches: next);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final basicLabels = {
      'name': marketFieldLabels['name']!,
      'description': marketFieldLabels['description']!,
    };

    final ddraScore = DdraScore(
      dor: _parseDdraScore(controllers['ddra_dor']?.text),
      dinheiro: _parseDdraScore(controllers['ddra_dinheiro']?.text),
      repeticao: _parseDdraScore(controllers['ddra_repeticao']?.text),
      acesso: _parseDdraScore(controllers['ddra_acesso']?.text),
    );

    final nicheCount = structured.nicheCount;

    return PopScope(
      canPop: allowClose,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) close();
      },
      child: Dialog.fullscreen(
        backgroundColor: kAlnBackground,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            automaticallyImplyLeading: false,
            leading: IconButton(
              onPressed: busy ? null : close,
              icon: const Icon(Icons.close),
            ),
            title: FlowAppBarTitle(
              title: 'Mercado · $nicheCount ${nicheCount == 1 ? 'nicho' : 'nichos'}',
              icon: Icons.public,
            ),
            actions: [
              TextButton.icon(
                onPressed: busy
                    ? null
                    : () {
                        Navigator.pop(context);
                        abrirAssistente(context, fluxo: 'business_market');
                      },
                icon: const Icon(Icons.smart_toy_outlined, size: 16),
                label: const Text('Assistente Tri'),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 880),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 1. Título e Descrição do Mercado
                          CompanyTextFields(
                            controllers: controllers,
                            labels: basicLabels,
                            enabled: !busy,
                          ),

                          // 2. Contexto do Setor (+500 mil clínicas, +70 mil estúdios, +90 mil farmácias, 30% no-show)
                          Container(
                            margin: const EdgeInsets.only(bottom: 18),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F1117),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.4)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.bar_chart_rounded, color: Color(0xFF38BDF8), size: 20),
                                        const SizedBox(width: 8),
                                        Text(
                                          'Contexto do Setor',
                                          style: alnText(14, weight: FontWeight.w700, color: Colors.white),
                                        ),
                                      ],
                                    ),
                                    Wrap(
                                      spacing: 8,
                                      children: [
                                        OutlinedButton.icon(
                                          onPressed: busy
                                              ? null
                                              : () => setState(() {
                                                    structured = structured.copyWith(
                                                      sectorContext: [...kDefaultSectorStats],
                                                    );
                                                  }),
                                          icon: const Icon(Icons.auto_fix_high_outlined, size: 15),
                                          label: const Text('Inserir exemplos'),
                                        ),
                                        FilledButton.tonalIcon(
                                          onPressed: busy ? null : _addSectorStatDialog,
                                          icon: const Icon(Icons.add, size: 16),
                                          label: const Text('Adicionar contexto'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Exemplos: +500 mil clínicas e consultórios · +70 mil estúdios e academias · +90 mil farmácias no Brasil · 30% de no-show médio na agenda.',
                                  style: alnText(12, color: kAlnTextSec),
                                ),
                                const SizedBox(height: 12),
                                if (structured.sectorContext.isNotEmpty)
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 10,
                                    children: [
                                      for (int i = 0; i < structured.sectorContext.length; i++)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                          decoration: BoxDecoration(
                                            color: kAlnSurface,
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.35)),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    structured.sectorContext[i].value,
                                                    style: alnText(16, weight: FontWeight.w900, color: Colors.white),
                                                  ),
                                                  Text(
                                                    structured.sectorContext[i].label,
                                                    style: alnText(11, color: kAlnTextSec),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(width: 8),
                                              IconButton(
                                                visualDensity: VisualDensity.compact,
                                                icon: const Icon(Icons.close, size: 15, color: Colors.white54),
                                                onPressed: busy
                                                    ? null
                                                    : () => setState(() {
                                                          final next = [...structured.sectorContext]..removeAt(i);
                                                          structured = structured.copyWith(sectorContext: next);
                                                        }),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                              ],
                            ),
                          ),

                          // 3. ONDE A IA ENTRA NA JORNADA (Atrai, Captura, Converte, Entrega, Fideliza)
                          Container(
                            margin: const EdgeInsets.only(bottom: 18),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F1117),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.4)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.timeline_rounded, color: Color(0xFF818CF8), size: 20),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'ONDE A IA ENTRA NA JORNADA (Atrai · Captura · Converte · Entrega · Fideliza)',
                                        style: alnText(14, weight: FontWeight.w700, color: Colors.white),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Use o botão "+" de cada etapa para adicionar alavancas e pontos de atuação.',
                                  style: alnText(12, color: kAlnTextSec),
                                ),
                                const SizedBox(height: 12),
                                for (final stage in structured.valueChain)
                                  Container(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: kAlnSurface.withValues(alpha: 0.65),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: kAlnBorder),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              stage.title,
                                              style: alnText(13, weight: FontWeight.w800, color: Colors.white),
                                            ),
                                            const SizedBox(width: 8),
                                            InkWell(
                                              onTap: busy ? null : () => _addStageItemDialog(stage),
                                              borderRadius: BorderRadius.circular(6),
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFF6366F1).withValues(alpha: 0.2),
                                                  borderRadius: BorderRadius.circular(6),
                                                  border: Border.all(color: const Color(0xFF818CF8)),
                                                ),
                                                child: Text(
                                                  '+ Adicionar',
                                                  style: alnText(11, weight: FontWeight.w700, color: const Color(0xFF818CF8)),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 6,
                                          children: [
                                            for (int idx = 0; idx < stage.items.length; idx++)
                                              Chip(
                                                label: Text(stage.items[idx], style: alnText(11)),
                                                backgroundColor: const Color(0xFF0F1117),
                                                side: const BorderSide(color: kAlnBorder),
                                                visualDensity: VisualDensity.compact,
                                                onDeleted: busy
                                                    ? null
                                                    : () => setState(() {
                                                          final nextItems = [...stage.items]..removeAt(idx);
                                                          structured = structured.copyWith(
                                                            valueChain: structured.valueChain.map((s) {
                                                              if (s.key == stage.key) {
                                                                return s.copyWith(items: nextItems);
                                                              }
                                                              return s;
                                                            }).toList(),
                                                          );
                                                        }),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),

                          // 4. Nichos do Mercado (com contagem automática + Playbook Oportunidade / Solução / A conta)
                          Container(
                            margin: const EdgeInsets.only(bottom: 18),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F1117),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: kBizCyan.withValues(alpha: 0.45)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.layers_outlined, color: kBizCyan, size: 20),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            'Nichos do Mercado ($nicheCount)',
                                            style: alnText(14, weight: FontWeight.w800, color: Colors.white),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                    FilledButton.icon(
                                      onPressed: busy ? null : () => _openNicheEditor(),
                                      icon: const Icon(Icons.add, size: 16),
                                      label: const Text('Adicionar nicho'),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Cada nicho adicionado incrementa o contador do mercado e possui as abas Oportunidade, Solução e A conta.',
                                  style: alnText(12, color: kAlnTextSec),
                                ),
                                const SizedBox(height: 12),
                                if (structured.niches.isEmpty)
                                  Text(
                                    'Nenhum nicho cadastrado neste mercado.',
                                    style: alnText(12, color: kAlnTextSec),
                                  )
                                else
                                  for (int i = 0; i < structured.niches.length; i++)
                                    Container(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: kAlnSurface,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: kAlnBorder),
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  '${i + 1}. ${structured.niches[i].name}',
                                                  style: alnText(14, weight: FontWeight.w700),
                                                ),
                                                if (structured.niches[i].description.isNotEmpty)
                                                  Text(
                                                    structured.niches[i].description,
                                                    style: alnText(12, color: kAlnTextSec),
                                                  ),
                                              ],
                                            ),
                                          ),
                                          TextButton.icon(
                                            onPressed: busy
                                                ? null
                                                : () => _openNicheEditor(
                                                      existing: structured.niches[i],
                                                      index: i,
                                                      tabIndex: 0,
                                                    ),
                                            icon: const Icon(Icons.edit_note_rounded, size: 17),
                                            label: const Text('Abrir Playbook'),
                                          ),
                                          IconButton(
                                            icon: const Icon(Icons.delete_outline, size: 18, color: Color(0xFFEF4444)),
                                            onPressed: busy
                                                ? null
                                                : () => setState(() {
                                                      final next = [...structured.niches]..removeAt(i);
                                                      structured = structured.copyWith(niches: next);
                                                    }),
                                          ),
                                        ],
                                      ),
                                    ),
                              ],
                            ),
                          ),

                          // ── Mecanismo D.D.R.A (Notas de 1 a 5) ──
                          Container(
                            margin: const EdgeInsets.only(bottom: 18),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: ddraScore.cortado
                                  ? const Color(0xFFEF4444).withValues(alpha: 0.08)
                                  : kAlnSurface.withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: ddraScore.cortado
                                    ? const Color(0xFFEF4444).withValues(alpha: 0.5)
                                    : kAlnBorder,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      ddraScore.cortado
                                          ? Icons.gavel_rounded
                                          : Icons.analytics_outlined,
                                      color: ddraScore.statusCor,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Mecanismo D.D.R.A (Validação e Priorização)',
                                        style: alnText(14, weight: FontWeight.w700, color: Colors.white),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (ddraScore.temNotas)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: ddraScore.statusCor.withValues(alpha: 0.16),
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(color: ddraScore.statusCor.withValues(alpha: 0.4)),
                                        ),
                                        child: Text(
                                          ddraScore.statusTexto,
                                          style: alnText(11, weight: FontWeight.w700, color: ddraScore.statusCor),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Atribua nota de 1 a 5 em cada letra. Acesso < 3 descarta a vertical imediatamente.',
                                  style: alnText(12, color: kAlnTextSec),
                                ),
                                const SizedBox(height: 16),
                                for (final entry in ddraLabels.entries) ...[
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: DropdownButtonFormField<int>(
                                      isExpanded: true,
                                      initialValue: _parseDdraScore(controllers[entry.key]?.text),
                                      decoration: InputDecoration(
                                        labelText: entry.value,
                                        border: const OutlineInputBorder(),
                                        isDense: true,
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                      ),
                                      items: const [
                                        DropdownMenuItem(
                                          value: 0,
                                          child: Text('Não avaliado (0)', style: TextStyle(color: Colors.white54)),
                                        ),
                                        DropdownMenuItem(
                                          value: 1,
                                          child: Text('1 - Péssimo / Crítico / Sem acesso'),
                                        ),
                                        DropdownMenuItem(
                                          value: 2,
                                          child: Text('2 - Baixo / Difícil'),
                                        ),
                                        DropdownMenuItem(
                                          value: 3,
                                          child: Text('3 - Médio / Razoável'),
                                        ),
                                        DropdownMenuItem(
                                          value: 4,
                                          child: Text('4 - Bom / Acesso Direto'),
                                        ),
                                        DropdownMenuItem(
                                          value: 5,
                                          child: Text('5 - Excelente / Urgência Máxima'),
                                        ),
                                      ],
                                      onChanged: busy
                                          ? null
                                          : (val) {
                                              setState(() {
                                                controllers[entry.key]?.text = (val == null || val == 0) ? '' : '$val';
                                              });
                                            },
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),

                          // ── Linha de Raciocínio Estratégico (1 a 5) ──
                          Container(
                            margin: const EdgeInsets.only(bottom: 18),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F1117),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.4)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF4F46E5).withValues(alpha: 0.25),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Icon(Icons.alt_route_rounded, color: Color(0xFF818CF8), size: 18),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Linha de Raciocínio Estratégico (1 a 5)',
                                        style: alnText(14, weight: FontWeight.w700, color: Colors.white),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                for (final entry in teseMarketLabels.entries) ...[
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: TextFormField(
                                      controller: controllers[entry.key],
                                      enabled: !busy,
                                      maxLines: (entry.key == 'tese_mercado') ? 1 : 2,
                                      decoration: InputDecoration(
                                        labelText: entry.value,
                                        border: const OutlineInputBorder(),
                                        isDense: true,
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),

                          // Situação (Ativo / Arquivado)
                          DropdownButtonFormField<String>(
                            initialValue: status,
                            decoration: const InputDecoration(
                              labelText: 'Situação',
                              border: OutlineInputBorder(),
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'ativo',
                                child: Text('Ativo'),
                              ),
                              DropdownMenuItem(
                                value: 'arquivado',
                                child: Text('Arquivado'),
                              ),
                            ],
                            onChanged: busy
                                ? null
                                : (value) => setState(() => status = value!),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    error!,
                    style: alnText(12, color: Colors.orangeAccent),
                  ),
                ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: FilledButton.icon(
                    onPressed: busy ? null : save,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(busy ? 'Salvando…' : 'Salvar mercado'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
