import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/flow_header.dart';
import '../../alinhamento/presentation/alinhamento_theme.dart';
import '../../alinhamento/presentation/imob_ai_io_dialogs.dart';
import '../../alinhamento/presentation/triforce_infraestruturas_screen.dart' show infraestruturasProvider;
import '../data/culture_ai.dart';
import '../data/culture_identity.dart';
import 'culture_widgets.dart';
import 'planning_provider.dart';

/// Cultura & Propósito como a "constituição viva" da empresa: capa + cinco capítulos.
class PlanningCultureScreen extends ConsumerStatefulWidget {
  final bool embeddedInTriforce;
  const PlanningCultureScreen({super.key, this.embeddedInTriforce = false});

  @override
  ConsumerState<PlanningCultureScreen> createState() => _PlanningCultureScreenState();
}

class _PlanningCultureScreenState extends ConsumerState<PlanningCultureScreen> {
  final _chapterKeys = [for (var i = 0; i < kCultureChapters.length; i++) GlobalKey()];

  String _read(CultureField f) => ref.read(planningProvider).culture(f);

  Future<void> _edit(CultureField field) async {
    final multiline = field != CultureField.companyName;
    final result = await showImobFieldsDialog(
      context,
      title: '${field.title}\n${field.hint}',
      fields: [(field.title, _read(field), multiline)],
    );
    if (result == null || !mounted) return;
    ref.read(planningProvider.notifier).updateCulture({field: result.first});
  }

  /// Todas as infras da empresa; vazio se a consulta falhar (o prompt usa as fixas).
  Future<List<CultureInfra>> _infras() async {
    // O provider é autoDispose: o listener o mantém vivo até a resposta chegar.
    final sub = ref.listenManual(infraestruturasProvider, (_, _) {});
    try {
      final infras = await ref.read(infraestruturasProvider.future);
      return [for (final i in infras) (key: '${i['key']}', nome: '${i['nome']}', estagio: '${i['estagio']}')];
    } catch (_) {
      return const [];
    } finally {
      sub.close();
    }
  }

  Future<void> _prompt() async {
    final infras = await _infras();
    if (!mounted) return;
    await showImobPrompt(
      context,
      title: 'Prompt IA · Cultura & Propósito',
      prompt: buildCulturePrompt(_read, infras: infras),
      onImport: _import,
    );
  }

  Future<void> _import() async {
    final result = await showImobImport<CultureImport>(
      context,
      title: 'Importar identidade',
      parse: CultureImport.fromAiText,
      counts: (imp) => imp.counts(),
    );
    if (result == null || !mounted) return;
    final (imp, replace) = result;
    ref.read(planningProvider.notifier).updateCulture(imp.changes(_read, replace: replace));
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: cultureMarkdown(_read)));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Documento copiado.')));
  }

  void _goTo(int chapter) {
    final target = _chapterKeys[chapter - 1].currentContext;
    if (target != null) {
      Scrollable.ensureVisible(target, duration: const Duration(milliseconds: 400), curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(planningProvider);
    final embedded = widget.embeddedInTriforce;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: FlowHeader(
        title: 'Cultura & Propósito',
        icon: Icons.favorite_rounded,
        automaticallyImplyLeading: !embedded,
        leading: embedded
            ? null
            : IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
                onPressed: () => context.pop(),
              ),
      ),
      body: !state.loaded
          ? Center(child: state.error == null ? const CircularProgressIndicator() : _errorBanner(state.error!))
          : LayoutBuilder(
              builder: (_, constraints) {
                final wide = constraints.maxWidth >= 1000;
                final content = SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 96),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1040),
                      child: _document(state, showChips: !wide),
                    ),
                  ),
                );
                if (!wide) return content;
                return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _index(state),
                  Expanded(child: content),
                ]);
              },
            ),
    );
  }

  Widget _errorBanner(String message) => Container(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFF87171).withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFF87171).withValues(alpha: 0.4)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.cloud_off_rounded, color: Color(0xFFF87171), size: 20),
          const SizedBox(width: 10),
          Flexible(child: Text(message, style: alnText(13))),
          const SizedBox(width: 10),
          TextButton(
            onPressed: () => ref.read(planningProvider.notifier).retry(),
            child: const Text('Tentar de novo'),
          ),
        ]),
      );

  /// Preenchidos/total de um capítulo.
  String _progress(PlanningState state, int chapter) {
    final fields = CultureField.values.where((f) => f.chapter == chapter).toList();
    return '${fields.where((f) => state.culture(f).trim().isNotEmpty).length}/${fields.length}';
  }

  Widget _index(PlanningState state) => SizedBox(
        width: 190,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 0, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var c = 1; c <= kCultureChapters.length; c++)
              InkWell(
                onTap: () => _goTo(c),
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  child: Row(children: [
                    Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: kCultureColors[c])),
                    const SizedBox(width: 10),
                    Expanded(child: Text(kCultureChapters[c - 1].$1, style: alnText(14, weight: FontWeight.w700))),
                    Text(_progress(state, c), style: alnText(12, color: kAlnTextSec)),
                  ]),
                ),
              ),
          ]),
        ),
      );

  Widget _document(PlanningState state, {required bool showChips}) {
    bool filled(CultureField f) => state.culture(f).trim().isNotEmpty;
    final missing = CultureField.values.where((f) => !filled(f)).toList();

    Widget card(CultureField f) => CultureFieldCard(
          field: f,
          value: state.culture(f),
          onEdit: () => _edit(f),
          onPrompt: _prompt,
        );

    /// Dois blocos lado a lado quando há largura.
    Widget pair(CultureField a, CultureField b) => LayoutBuilder(
          builder: (_, c) => c.maxWidth < 700
              ? Column(children: [card(a), const SizedBox(height: 14), card(b)])
              : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: card(a)),
                  const SizedBox(width: 14),
                  Expanded(child: card(b)),
                ]),
        );

    const gap = SizedBox(height: 14);
    final chapters = <List<Widget>>[
      [pair(CultureField.purpose, CultureField.mission)],
      [card(CultureField.vision), gap, card(CultureField.milestones)],
      [card(CultureField.pillars), gap, card(CultureField.coreValues)],
      [
        pair(CultureField.idealCustomer, CultureField.enemy),
        gap,
        pair(CultureField.promise, CultureField.differentials),
      ],
      [
        card(CultureField.neverDo),
        gap,
        pair(CultureField.decisionCriteria, CultureField.rituals),
        gap,
        card(CultureField.toneOfVoice),
      ],
    ];

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (state.error != null) _errorBanner(state.error!),
      CultureHero(
        name: state.culture(CultureField.companyName),
        manifesto: state.culture(CultureField.manifesto),
        filled: CultureField.values.length - missing.length,
        total: CultureField.values.length,
        nextMissing: missing.isEmpty ? null : missing.first.title,
        onEdit: _edit,
        onPrompt: _prompt,
        onImport: _import,
        onCopy: _copy,
      ),
      if (showChips) ...[
        const SizedBox(height: 16),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (var c = 1; c <= kCultureChapters.length; c++)
            ActionChip(
              label: Text('${kCultureChapters[c - 1].$1} ${_progress(state, c)}'),
              onPressed: () => _goTo(c),
            ),
        ]),
      ],
      for (var i = 0; i < chapters.length; i++) ...[
        CultureChapterTitle(i + 1, key: _chapterKeys[i]),
        ...chapters[i],
      ],
    ]);
  }
}
