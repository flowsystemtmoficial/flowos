import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/business.dart';
import '../data/imob_niche_io.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'imob_ai_io_dialogs.dart';
import 'imob_epic_widgets.dart';
import 'imob_narrative_widgets.dart' show kImobAutoRefresh;
import 'infra_workspace_config.dart';
import 'triforce_imobgrowth_niche_common.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

/// Campo do banco, título, subtítulo, cor, ícone de cada item e o texto salvo.
typedef _Manual = (String, String, String, Color, IconData, String Function(BizManual));

final List<_Manual> _kManuals = [
  (
    'sales_script',
    'Roteiro de vendas',
    'Pergunta de abertura, conta do ganho e o que não prometer',
    const Color(0xFF34D399),
    Icons.forum_outlined,
    (m) => m.salesScript,
  ),
  (
    'onboarding_plan',
    'Plano de onboarding',
    'A primeira semana e o que o painel mostra',
    const Color(0xFFA78BFA),
    Icons.flag_outlined,
    (m) => m.onboardingPlan,
  ),
  (
    'support_manual',
    'Manual de suporte',
    'Como atender e o que fazer quando algo falha',
    const Color(0xFF60A5FA),
    Icons.support_agent_rounded,
    (m) => m.supportManual,
  ),
  (
    'legal_checklist',
    'Checklist jurídico',
    'Regras que todo canal precisa respeitar',
    const Color(0xFFFBBF24),
    Icons.gavel_rounded,
    (m) => m.legalChecklist,
  ),
];

/// Triforce › Infraestruturas de IA › (infra) › Manuais: a operação que não é marca.
class TriforceImobGrowthManualsScreen extends ConsumerStatefulWidget {
  const TriforceImobGrowthManualsScreen({super.key});

  @override
  ConsumerState<TriforceImobGrowthManualsScreen> createState() => _ManualsState();
}

class _ManualsState extends ConsumerState<TriforceImobGrowthManualsScreen> {
  bool _saving = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(kImobAutoRefresh, (_) {
      if (!mounted || _saving) return;
      ref.invalidate(businessProvider);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? const Color(0xFFB91C1C) : const Color(0xFF065F46),
    ));
  }

  /// Edita um manual e regrava a linha inteira, mantendo os outros três.
  Future<void> _edit(BizInfra infra, BizManual? manual, _Manual item) async {
    String stored(_Manual m) => manual == null ? '' : m.$6(manual);
    final v = await showImobFieldsDialog(context, title: item.$2, fields: [
      ('Um item por linha', stored(item), true),
    ]);
    if (v == null || !mounted) return;
    setState(() => _saving = true);
    try {
      await ref.read(businessRepositoryProvider).salvar('manual', {
        'id': manual?.id,
        'infrastructure_id': infra.id,
        for (final m in _kManuals) m.$1: m.$1 == item.$1 ? v.first : stored(m),
      });
      ref.invalidate(businessProvider);
      _snack('${item.$2}: salvo.');
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Texto salvo de cada manual, pela chave do banco.
  Map<String, String> _values(BizManual? manual) =>
      {for (final m in _kManuals) m.$1: manual == null ? '' : m.$6(manual)};

  /// Manual salvo da infra no momento (a tela se atualiza sozinha enquanto os diálogos estão abertos).
  BizManual? _currentManual(BizInfra infra) =>
      ref.read(businessProvider).valueOrNull?.manuals.where((m) => m.infrastructureId == infra.id).firstOrNull;

  Future<void> _import(BizInfra infra) async {
    final result = await showImobImport<ImobManualImport>(
      context,
      title: 'Importar manuais da IA',
      parse: ImobManualImport.parse,
      counts: (v) => v.counts,
      allowReplace: _currentManual(infra) != null,
    );
    if (result == null || !mounted) return;
    final manual = _currentManual(infra);
    setState(() => _saving = true);
    try {
      await ref.read(businessRepositoryProvider).salvar('manual', {
        'id': manual?.id,
        'infrastructure_id': infra.id,
        ...result.$1.applyTo(_values(manual), replace: result.$2),
      });
      ref.invalidate(businessProvider);
      _snack('Manuais importados.');
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _prompt(BizInfra infra) {
    final cfg = InfraWorkspaceScope.of(context);
    final infraCtx = watchImobInfraContext(ref, fallbackName: cfg.label);
    final market = watchImobGrowthMarket(ref);
    final focus = market == null ? null : imobFocusNiche(market);
    final data = ref.read(businessProvider).valueOrNull;
    final persona = data?.personas.where((p) => p.infrastructureId == infra.id && p.status != 'arquivada').firstOrNull;
    // Mesma marca que a tela de Marca mostra: a primeira ativa por nome.
    final brands = (data?.brands.where((b) => b.infrastructureId == infra.id && b.status != 'arquivada').toList() ?? [])
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final brand = brands.firstOrNull;
    showImobPrompt(
      context,
      title: 'Prompt dos manuais do ${cfg.label}',
      onImport: _saving ? null : () => _import(infra),
      prompt: buildImobManualsPrompt(
        sector: cfg.sector,
        infraName: cfg.label,
        mechanism: infraCtx.mechanism,
        offer: infraCtx.offer,
        focusNiche: focus == null ? '' : '${focus.name}${focus.description.isEmpty ? '' : ' (${focus.description})'}',
        personaSummary: persona == null ? '' : '${persona.name}${persona.profile.isEmpty ? '' : ': ${persona.profile}'}',
        brandVoice: brand?.voiceTone ?? '',
        masterMessage: brand?.masterMessage ?? '',
        avoidTerms: brand?.avoidTerms ?? '',
        current: _values(_currentManual(infra)),
      ),
    );
  }

  Widget _chapter(int number, BizInfra infra, BizManual? manual, _Manual item) {
    final (_, title, subtitle, color, icon, read) = item;
    final lines = manual == null ? const <String>[] : imobLines(read(manual));
    return ImobChapter(
      number: number,
      title: title,
      subtitle: subtitle,
      color: color,
      onEdit: _saving ? null : () => _edit(infra, manual, item),
      collapsible: true,
      child: lines.isEmpty
          ? const ImobChapterHint('Ainda não preenchido.')
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final line in lines)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: imobPanel(color, fill: 0.07),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(icon, size: 16, color: color),
                    const SizedBox(width: 10),
                    Expanded(child: SelectableText(line, style: alnText(13, color: Colors.white70).copyWith(height: 1.45))),
                  ]),
                ),
            ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(businessProvider);
    final data = async.valueOrNull;
    final infra = data == null ? null : watchImobGrowthInfra(ref, data);
    final manual = data == null || infra == null
        ? null
        : data.manuals.where((m) => m.infrastructureId == infra.id).firstOrNull;
    final cfg = InfraWorkspaceScope.of(context);

    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          Icon(Icons.library_books_outlined, color: cfg.accent),
          const SizedBox(width: 10),
          Flexible(child: Text('${cfg.label} · Manuais', style: alnText(18, weight: FontWeight.w800))),
          if (_saving) ...[
            const SizedBox(width: 12),
            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
          ],
        ]),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(businessProvider)),
        data: (_) {
          if (infra == null) return const ImobWorkspaceGate();
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: ImobAiButtons(onPrompt: () => _prompt(infra)),
                  ),
                  const SizedBox(height: 12),
                  for(var i = 0; i < _kManuals.length; i++) _chapter(i + 1, infra, manual, _kManuals[i]),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }
}
