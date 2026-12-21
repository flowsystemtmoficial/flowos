import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../dashboard/presentation/flowos_mindmap_export.dart' show saveMindMapExport, utf8Bytes;
import '../data/business.dart';
import '../data/business_market.dart';
import '../data/imob_playbook_builder.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'services/imob_playbook_pdf.dart';
import 'triforce_imobgrowth_niche_common.dart';

const _kGood = Color(0xFF34D399);
const _kAi = Color(0xFFA78BFA);

/// Triforce › Operação › Infraestruturas de IA › ImobGrowth › Playbook
///
/// Reúne numa página só tudo o que está salvo nas outras telas (Mercado, Nichos, Dores,
/// Persona, Marca, Mecanismo/Oferta, Infraestrutura e Precificação) para exportar em
/// Markdown, JSON ou PDF, ou copiar direto para uma IA.
class TriforceImobGrowthPlaybookScreen extends ConsumerStatefulWidget {
  const TriforceImobGrowthPlaybookScreen({super.key});

  @override
  ConsumerState<TriforceImobGrowthPlaybookScreen> createState() => _PlaybookState();
}

class _PlaybookState extends ConsumerState<TriforceImobGrowthPlaybookScreen> {
  final Set<String> _off = {};
  bool _busy = false;

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? const Color(0xFFB91C1C) : const Color(0xFF065F46),
    ));
  }

  Set<String> _selected(ImobPlaybook pb) => {for (final s in pb.sections) if (!_off.contains(s.id)) s.id};

  Future<void> _copy(String text, String ok) async {
    await Clipboard.setData(ClipboardData(text: text));
    _snack(ok);
  }

  Future<void> _run(Future<void> Function() job) async {
    setState(() => _busy = true);
    try {
      await job();
    } catch (e) {
      _snack('Falha ao exportar: ${'$e'.replaceFirst('Exception: ', '')}', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveText(String text, String name, String mime) => _run(() async {
        final dest = await saveMindMapExport(bytes: utf8Bytes(text), fileName: name, mimeType: mime);
        _snack(dest == null || dest.isEmpty ? 'Arquivo $name pronto.' : 'Salvo: $dest');
      });

  Future<void> _savePdf(String markdown) => _run(() async {
        final bytes = await buildImobPlaybookPdf(markdown);
        await Printing.sharePdf(bytes: bytes, filename: 'playbook-imobgrowth.pdf');
      });

  @override
  Widget build(BuildContext context) {
    final bizAsync = ref.watch(businessProvider);
    final marketAsync = ref.watch(businessMarketsProvider);
    final market = watchImobGrowthMarket(ref);
    final data = bizAsync.valueOrNull;
    final infra = data == null ? null : watchImobGrowthInfra(ref, data);

    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          const Icon(Icons.menu_book_rounded, color: kImobAccent),
          const SizedBox(width: 10),
          Flexible(child: Text('ImobGrowth · Playbook', style: alnText(18, weight: FontWeight.w800))),
          if (_busy) ...[
            const SizedBox(width: 12),
            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
          ],
        ]),
        actions: [
          IconButton(
            tooltip: 'Atualizar',
            onPressed: () {
              ref.invalidate(businessProvider);
              ref.invalidate(businessMarketsProvider);
              ref.invalidate(imobGrowthWorkspaceProvider);
            },
            icon: const Icon(Icons.refresh_rounded, color: kAlnTextSec),
          ),
        ],
      ),
      body: () {
        if (bizAsync.isLoading || marketAsync.isLoading) return const Center(child: CircularProgressIndicator());
        final err = bizAsync.error ?? marketAsync.error;
        if (err != null) {
          return Center(child: Text('Erro ao carregar: $err', style: alnText(13, color: Colors.redAccent)));
        }
        if (market == null || infra == null || data == null) return const ImobWorkspaceGate();

        final pb = buildImobPlaybook(
          market: market,
          infra: infra,
          personas: data.personas,
          brands: data.brands,
          manuals: data.manuals,
          offers: data.offers,
        );
        final selected = _selected(pb);
        final md = pb.toMarkdown(only: selected, includeEmpty: false);
        final aiText = '${ImobPlaybook.aiPreamble}$md';
        final disabled = _busy || selected.isEmpty;

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _Panel(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Tudo do ImobGrowth numa página só',
                        style: alnText(18, weight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(
                      '${pb.filledCount} de ${pb.sections.length} seções preenchidas. '
                      'Marque o que entra no documento e exporte ou copie para uma IA.',
                      style: alnText(12.5, color: kAlnTextSec),
                    ),
                    const SizedBox(height: 14),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final s in pb.sections)
                        FilterChip(
                          selected: selected.contains(s.id),
                          showCheckmark: false,
                          avatar: Icon(
                            s.isEmpty ? Icons.radio_button_unchecked_rounded : Icons.check_circle_rounded,
                            size: 16,
                            color: s.isEmpty ? kAlnTextSec : _kGood,
                          ),
                          label: Text(s.title),
                          selectedColor: kImobAccent.withValues(alpha: 0.25),
                          onSelected: (v) => setState(() => v ? _off.remove(s.id) : _off.add(s.id)),
                        ),
                    ]),
                    const SizedBox(height: 16),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: _kAi, foregroundColor: Colors.black),
                        onPressed: disabled ? null : () => _copy(aiText, 'Playbook copiado com instrução para IA.'),
                        icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                        label: const Text('Copiar para IA'),
                      ),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: kImobAccent),
                        onPressed: disabled ? null : () => _savePdf(md),
                        icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                        label: const Text('Exportar PDF'),
                      ),
                      OutlinedButton.icon(
                        onPressed: disabled ? null : () => _saveText(md, 'playbook-imobgrowth.md', 'text/markdown'),
                        icon: const Icon(Icons.description_outlined, size: 18),
                        label: const Text('Baixar .md'),
                      ),
                      OutlinedButton.icon(
                        onPressed: disabled
                            ? null
                            : () => _saveText(pb.toJson(only: selected), 'playbook-imobgrowth.json', 'application/json'),
                        icon: const Icon(Icons.data_object_rounded, size: 18),
                        label: const Text('Baixar .json'),
                      ),
                      OutlinedButton.icon(
                        onPressed: disabled ? null : () => _copy(md, 'Markdown copiado.'),
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: const Text('Copiar Markdown'),
                      ),
                    ]),
                  ]),
                ),
                const SizedBox(height: 14),
                _Panel(
                  child: selected.isEmpty
                      ? Text('Selecione ao menos uma seção.', style: alnText(13, color: kAlnTextSec))
                      : SelectableText(
                          md,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12.5,
                            height: 1.5,
                            color: Color(0xFFE5E7EB),
                          ),
                        ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Seções ainda vazias ficam de fora do arquivo. Preencha-as nas telas do menu e volte aqui: '
                  'o Playbook é montado na hora com o que está salvo.',
                  style: alnText(11.5, color: kAlnTextSec),
                ),
              ]),
            ),
          ),
        );
      }(),
    );
  }
}

class _Panel extends StatelessWidget {
  final Widget child;
  const _Panel({required this.child});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: kAlnBorder),
        ),
        child: child,
      );
}
