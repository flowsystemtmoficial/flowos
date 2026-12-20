import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../dashboard/presentation/flowos_mindmap_export.dart' show saveMindMapExport, utf8Bytes;
import '../data/business.dart';
import '../data/business_market.dart';
import '../data/company_map.dart';
import '../data/imob_market_export.dart';
import '../data/imob_market_map.dart';
import 'services/imob_playbook_pdf.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'imob_ai_io_dialogs.dart';
import 'imob_narrative_widgets.dart';
import 'infra_workspace_config.dart';
import 'triforce_imobgrowth_niche_common.dart';

const _kStageColors = {
  'atrai': Color(0xFF38BDF8),
  'captura': Color(0xFF818CF8),
  'converte': Color(0xFF10B981),
  'entrega': Color(0xFFF59E0B),
  'fideliza': Color(0xFFF472B6),
};
const _kGood = Color(0xFF34D399);
const _kBad = Color(0xFFF87171);
const _kAi = Color(0xFFA78BFA);
const _kAmber = Color(0xFFF59E0B);
const _kPink = Color(0xFFF472B6);
const _kIndigo = Color(0xFF818CF8);
const _kSky = Color(0xFF38BDF8);

/// A tela se atualiza sozinha: a cada [_kAutoRefresh] relê o mercado do servidor.
const _kAutoRefresh = Duration(seconds: 30);

/// Triforce › Operação › Infraestruturas de IA › ImobGrowth › Mercado
///
/// Leitura narrativa do mercado imobiliário em capítulos (sem cards, sem edição manual).
/// O mapeamento é gerado numa IA externa (prompt pronto) e importado de volta; a tela
/// acompanha o que está salvo e se atualiza sozinha.
class TriforceImobGrowthMarketScreen extends ConsumerStatefulWidget {
  const TriforceImobGrowthMarketScreen({super.key});

  @override
  ConsumerState<TriforceImobGrowthMarketScreen> createState() => _MarketState();
}

class _MarketState extends ConsumerState<TriforceImobGrowthMarketScreen> {
  bool _saving = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(_kAutoRefresh, (_) {
      if (!mounted || _saving) return;
      ref.invalidate(businessMarketsProvider);
      ref.invalidate(imobGrowthWorkspaceProvider);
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

  static Map<String, dynamic> _details(CompanyRow market) {
    final raw = market['details'];
    if (raw is String) {
      try {
        return companyRow(jsonDecode(raw));
      } catch (_) {
        return {};
      }
    }
    return companyRow(raw);
  }

  static String _today() {
    final d = DateTime.now();
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  Future<void> _save(CompanyRow market, ImobMarketMap map, {String ok = 'Mapeamento salvo.'}) async {
    setState(() => _saving = true);
    try {
      final stamped = map.merge(const ImobMarketMap(), atualizadoEm: _today());
      await ref.read(marketRepositoryProvider).save({
        'id': market['id'],
        'revision': market['revision'] ?? 0,
        'name': market['name'],
        'status': market['status'] ?? 'ativo',
        'details': {..._details(market), ...stamped.toDetailsFields()},
      });
      ref.invalidate(businessMarketsProvider);
      _snack(ok);
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _export(String kind, ImobMarketMap map, String marketName, String label) async {
    setState(() => _saving = true);
    try {
      final now = DateTime.now();
      final md = buildImobMarketMarkdown(map, marketName: marketName, infraLabel: label, exportedAt: now);
      switch (kind) {
        case 'copy':
          await Clipboard.setData(ClipboardData(text: md));
          _snack('Mercado copiado como texto.');
        case 'pdf':
          final bytes = await buildImobPlaybookPdf(md, title: '$label · Mercado');
          await Printing.sharePdf(bytes: bytes, filename: imobMarketExportFileName(label, now, 'pdf'));
        case 'md':
        case 'json':
          final isJson = kind == 'json';
          final name = imobMarketExportFileName(label, now, kind);
          final dest = await saveMindMapExport(
            bytes: utf8Bytes(isJson ? buildImobMarketJson(map) : md),
            fileName: name,
            mimeType: isJson ? 'application/json' : 'text/markdown',
          );
          _snack(dest == null || dest.isEmpty ? 'Arquivo $name pronto.' : 'Salvo: $dest');
      }
    } catch (e) {
      _snack('Falha ao exportar: ${'$e'.replaceFirst('Exception: ', '')}', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _showPrompt() =>
      showImobPrompt(context, title: 'Prompt do mapeamento de mercado', prompt: buildImobMarketPrompt(sector: InfraWorkspaceScope.of(context).sector));

  Future<void> _import(CompanyRow market, ImobMarketMap current) async {
    final result = await showImobImport<ImobMarketMap>(
      context,
      title: 'Importar mapeamento da IA',
      parse: ImobMarketMap.fromAiText,
      counts: (m) => m.counts,
    );
    if (result == null) return;
    final (incoming, replace) = result;
    await _save(market, current.merge(incoming, replace: replace),
        ok: replace ? 'Mapeamento substituído pela importação.' : 'Mapeamento mesclado com a importação.');
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(businessMarketsProvider);
    final market = watchImobGrowthMarket(ref);
    final business = ref.watch(businessProvider).valueOrNull;
    final infra = business == null ? null : watchImobGrowthInfra(ref, business);
    final cfg = InfraWorkspaceScope.of(context);

    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          Icon(Icons.public_rounded, color: cfg.accent),
          const SizedBox(width: 10),
          Flexible(child: Text('${cfg.label} · Mercado', style: alnText(18, weight: FontWeight.w800))),
          if (_saving) ...[
            const SizedBox(width: 12),
            const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
          ],
        ]),
      ),
      body: async.when(
        skipLoadingOnRefresh: true,
        skipLoadingOnReload: true,
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Erro ao carregar o mercado: $e', style: alnText(13, color: Colors.redAccent))),
        data: (_) {
          if (market == null) return const ImobWorkspaceGate();
          final map = ImobMarketMap.fromDetails(_details(market));
          final empty = map.sections.values.every((v) => !v);

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _Hero(
                    name: '${market['name'] ?? ''}',
                    infraName: infra?.name ?? cfg.label,
                    map: map,
                    busy: _saving,
                    onPrompt: _showPrompt,
                    onImport: () => _import(market, map),
                    onExport: empty ? null : (kind) => _export(kind, map, '${market['name'] ?? ''}', cfg.label),
                  ),
                  if (empty)
                    const _EmptyState()
                  else ...[
                    if (map.contextoSetor.isNotEmpty)
                      ImobChapter(
                        collapsible: true,
                        number: 1,
                        title: 'O tamanho do jogo',
                        subtitle: 'Os números que explicam o ritmo do mercado',
                        color: kImobAccent,
                        child: _SectorNumbers(stats: map.contextoSetor),
                      ),
                    if (!(map.tam.isEmpty && map.sam.isEmpty && map.som.isEmpty))
                      ImobChapter(
                        collapsible: true,
                        number: 2,
                        title: 'Quanto vale',
                        subtitle: 'Do mercado total até a fatia realmente alcançável',
                        color: _kIndigo,
                        child: _SizeRings(tam: map.tam, sam: map.sam, som: map.som),
                      ),
                    if (map.segmentos.isNotEmpty)
                      ImobChapter(
                        collapsible: true,
                        number: 3,
                        title: 'Quem compra',
                        subtitle: 'Segmentos: quantos são, quanto gastam e o que dói',
                        color: _kGood,
                        child: _Segments(items: map.segmentos),
                      ),
                    if (map.jornada.any((s) => !s.isEmpty))
                      ImobChapter(
                        collapsible: true,
                        number: 4,
                        title: 'A jornada e onde a IA entra',
                        subtitle: 'Toque numa etapa para ver o que acontece hoje e onde a IA pode atuar',
                        color: _kAi,
                        child: _Journey(stages: map.jornada),
                      ),
                    if (map.players.isNotEmpty)
                      ImobChapter(
                        collapsible: true,
                        number: 5,
                        title: 'Quem já disputa',
                        subtitle: 'Concorrentes, pontos fortes, fracos e a brecha de cada um',
                        color: _kAmber,
                        child: _Players(items: map.players),
                      ),
                    if (map.tendencias.isNotEmpty || map.regulacao.isNotEmpty)
                      ImobChapter(
                        collapsible: true,
                        number: 6,
                        title: 'O que está mudando',
                        subtitle: 'Tendências do setor e as regras do jogo',
                        color: _kSky,
                        child: _Trends(trends: map.tendencias, rules: map.regulacao),
                      ),
                    if (map.teses.values.any((v) => v.isNotEmpty) || map.perguntas.values.any((v) => v.isNotEmpty))
                      ImobChapter(
                        collapsible: true,
                        number: 7,
                        title: 'A lógica da oportunidade',
                        subtitle: 'Cinco passos que explicam por que este mercado vale a aposta',
                        color: _kPink,
                        child: _Theses(map: map),
                      ),
                    if (map.fontes.isNotEmpty) _Sources(items: map.fontes),
                  ],
                ]),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ───────────────────────────── Animações e utilitários ─────────────────────────────

// ───────────────────────────── Hero ─────────────────────────────

class _Hero extends StatelessWidget {
  final String name, infraName;
  final ImobMarketMap map;
  final bool busy;
  final VoidCallback onPrompt, onImport;
  final void Function(String kind)? onExport;
  const _Hero({
    required this.name,
    required this.infraName,
    required this.map,
    required this.busy,
    required this.onPrompt,
    required this.onImport,
    this.onExport,
  });

  @override
  Widget build(BuildContext context) {
    final pct = map.completeness;
    final wide = MediaQuery.sizeOf(context).width >= 860;
    final tese = map.teseUmaLinha.isNotEmpty ? map.teseUmaLinha : 'Mapeie o mercado ${name.isEmpty ? '' : '"$name" '}e veja a oportunidade.';

    final ring = SizedBox(
      width: 132,
      height: 132,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: pct),
        duration: const Duration(milliseconds: 1400),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => Stack(alignment: Alignment.center, children: [
          SizedBox.expand(child: CustomPaint(painter: _RingPainter(v))),
          Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${(v * 100).round()}%', style: alnText(26, weight: FontWeight.w900)),
            Text('mapeado', style: alnText(10.5, color: kAlnTextSec)),
          ]),
        ]),
      ),
    );

    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        const ImobLiveDot(),
        Text('${name.toUpperCase()} · MERCADO DA INFRA ${infraName.toUpperCase()}',
            style: alnText(11, weight: FontWeight.w800, color: kImobAccent, spacing: 1.6)),
        Text(map.atualizadoEm.isEmpty ? 'ao vivo' : 'ao vivo · atualizado em ${map.atualizadoEm}',
            style: alnText(11, color: kAlnTextSec)),
      ]),
      const SizedBox(height: 18),
      ImobGradientText(
        tese,
        colors: const [Colors.white, Color(0xFFBAE6FD), _kAi],
        style: alnText(wide ? 40 : 29, weight: FontWeight.w900, spacing: -0.8).copyWith(height: 1.12),
      ),
      if (map.resumo.isNotEmpty) ...[
        const SizedBox(height: 16),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Text(map.resumo, style: alnText(15, color: Colors.white70).copyWith(height: 1.55)),
        ),
      ],
      const SizedBox(height: 24),
      Wrap(spacing: 10, runSpacing: 10, children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: _kAi,
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          ),
          onPressed: onPrompt,
          icon: const Icon(Icons.auto_awesome_rounded, size: 18),
          label: const Text('Gerar prompt de IA'),
        ),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: kImobAccent,
            side: BorderSide(color: kImobAccent.withValues(alpha: 0.6)),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          ),
          onPressed: busy ? null : onImport,
          icon: const Icon(Icons.download_rounded, size: 18),
          label: const Text('Importar mapeamento'),
        ),
        PopupMenuButton<String>(
          enabled: !busy && onExport != null,
          tooltip: onExport == null ? 'Mapeie o mercado para exportar' : 'Exportar',
          onSelected: onExport,
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'pdf', child: Text('PDF')),
            PopupMenuItem(value: 'md', child: Text('Markdown (.md)')),
            PopupMenuItem(value: 'json', child: Text('JSON (reimportável)')),
            PopupMenuItem(value: 'copy', child: Text('Copiar texto')),
          ],
          child: IgnorePointer(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white70,
                side: const BorderSide(color: Colors.white24),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              ),
              onPressed: onExport == null || busy ? null : () {},
              icon: const Icon(Icons.ios_share_rounded, size: 18),
              label: const Text('Exportar'),
            ),
          ),
        ),
      ]),
    ]);

    return ImobReveal(
      child: Stack(children: [
        Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _GlowPainter()))),
        Padding(
          padding: EdgeInsets.fromLTRB(0, wide ? 56 : 36, 0, wide ? 56 : 36),
          child: wide
              ? Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  Expanded(child: text),
                  const SizedBox(width: 40),
                  ring,
                ])
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [text, const SizedBox(height: 28), ring]),
        ),
      ]),
    );
  }
}

class _GlowPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    void glow(Offset c, double r, Color color) {
      canvas.drawCircle(
        c,
        r,
        Paint()..shader = RadialGradient(colors: [color.withValues(alpha: 0.20), color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }

    glow(Offset(size.width * 0.12, size.height * 0.1), size.shortestSide * 0.9, kImobAccent);
    glow(Offset(size.width * 0.92, size.height * 0.6), size.shortestSide * 0.8, _kAi);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _RingPainter extends CustomPainter {
  final double value;
  _RingPainter(this.value);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = rect.deflate(8);
    canvas.drawArc(r, 0, math.pi * 2, false, Paint()..style = PaintingStyle.stroke..strokeWidth = 8..color = kAlnBorder);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..shader = const SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: math.pi * 1.5,
        colors: [kImobAccent, _kAi, _kGood],
        transform: GradientRotation(-math.pi / 2),
      ).createShader(rect);
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * value, false, p);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.value != value;
}

// ───────────────────────────── Capítulos ─────────────────────────────

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) => ImobReveal(
        delayMs: 200,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Column(children: [
            Icon(Icons.travel_explore_rounded, size: 56, color: _kAi.withValues(alpha: 0.8)),
            const SizedBox(height: 16),
            Text('O mapa do mercado aparece aqui', style: alnText(20, weight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(
              'Gere o prompt, cole numa IA com busca na web e importe o JSON.\nA página se atualiza sozinha assim que o mapeamento for salvo.',
              textAlign: TextAlign.center,
              style: alnText(13.5, color: kAlnTextSec).copyWith(height: 1.5),
            ),
          ]),
        ),
      );
}

// ───────────────────────────── 1 · Números do setor ─────────────────────────────

class _SectorNumbers extends StatelessWidget {
  final List<ImobSectorStat> stats;
  const _SectorNumbers({required this.stats});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final cols = c.maxWidth >= 900 ? 4 : (c.maxWidth >= 560 ? 2 : 1);
        final w = (c.maxWidth - (cols - 1) * 1) / cols;
        return Wrap(children: [
          for (var i = 0; i < stats.length; i++)
            ImobReveal(
              delayMs: 80 * (i % 8),
              child: Container(
                width: w,
                padding: const EdgeInsets.fromLTRB(22, 6, 18, 26),
                decoration: BoxDecoration(
                  border: Border(left: BorderSide(color: kImobAccent.withValues(alpha: 0.35), width: 2)),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  ImobCountUp(
                    stats[i].valor.isEmpty ? '—' : stats[i].valor,
                    gradient: const [Colors.white, kImobAccent],
                    style: alnText(38, weight: FontWeight.w900, spacing: -1),
                  ),
                  const SizedBox(height: 4),
                  Text(stats[i].rotulo, style: alnText(13, color: Colors.white70).copyWith(height: 1.4)),
                  if (stats[i].fonte.isNotEmpty || stats[i].ano.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text([stats[i].fonte, stats[i].ano].where((e) => e.isNotEmpty).join(' · '),
                        style: alnText(10.5, color: kAlnTextSec)),
                  ],
                ]),
              ),
            ),
        ]);
      });
}

// ───────────────────────────── 2 · TAM / SAM / SOM ─────────────────────────────

class _SizeRings extends StatelessWidget {
  final ImobSize tam, sam, som;
  const _SizeRings({required this.tam, required this.sam, required this.som});

  @override
  Widget build(BuildContext context) {
    final levels = [
      ('TAM', 'Mercado total', tam, _kSky),
      ('SAM', 'Mercado alcançável', sam, _kIndigo),
      ('SOM', 'Meta realista', som, _kGood),
    ];
    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 820;
      final d = math.min(wide ? 400.0 : c.maxWidth, 400.0);
      final rings = SizedBox(
        width: d,
        height: d,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 1300),
          curve: Curves.easeOutBack,
          builder: (context, t, _) => Stack(children: [
            Positioned.fill(child: CustomPaint(painter: _NestedCirclesPainter(t, [for (final l in levels) l.$4]))),
            for (final (i, (code, _, size, color)) in levels.indexed)
              Positioned(
                left: 0,
                right: 0,
                top: d * [0.10, 0.40, 0.69][i],
                child: Opacity(
                  opacity: t.clamp(0.0, 1.0),
                  child: Column(children: [
                    Text(code, style: alnText(11, weight: FontWeight.w900, color: color, spacing: 2)),
                    Text(size.valor.isEmpty ? '—' : size.valor,
                        textAlign: TextAlign.center,
                        style: alnText(i == 2 ? 17 : 22, weight: FontWeight.w900)),
                  ]),
                ),
              ),
          ]),
        ),
      );
      final legend = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (code, label, size, color) in levels)
          Padding(
            padding: const EdgeInsets.only(bottom: 22),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(width: 4, height: 62, margin: const EdgeInsets.only(right: 14), decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$code · $label'.toUpperCase(), style: alnText(10.5, weight: FontWeight.w800, color: color, spacing: 1.2)),
                  const SizedBox(height: 2),
                  Text(size.valor.isEmpty ? '—' : size.valor, style: alnText(22, weight: FontWeight.w900)),
                  if (size.conta.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(size.conta, style: alnText(12.5, color: Colors.white60).copyWith(height: 1.45)),
                  ],
                ]),
              ),
            ]),
          ),
      ]);
      return wide
          ? Row(crossAxisAlignment: CrossAxisAlignment.center, children: [rings, const SizedBox(width: 48), Expanded(child: legend)])
          : Column(children: [rings, const SizedBox(height: 28), legend]);
    });
  }
}

class _NestedCirclesPainter extends CustomPainter {
  final double t;
  final List<Color> colors;
  _NestedCirclesPainter(this.t, this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    final d = size.width;
    const factors = [1.0, 0.68, 0.38];
    final k = t.clamp(0.0, 1.0);
    for (var i = 0; i < 3; i++) {
      final r = d * factors[i] / 2 * k;
      final center = Offset(d / 2, d - r);
      final rect = Rect.fromCircle(center: center, radius: r);
      canvas.drawCircle(
        center,
        r,
        Paint()..shader = RadialGradient(colors: [colors[i].withValues(alpha: 0.30), colors[i].withValues(alpha: 0.07)]).createShader(rect),
      );
      canvas.drawCircle(center, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.6..color = colors[i].withValues(alpha: 0.8));
    }
  }

  @override
  bool shouldRepaint(covariant _NestedCirclesPainter old) => old.t != t;
}

// ───────────────────────────── Tabela aberta (segmentos e players) ─────────────────────────────

class _Col {
  final String label;
  final int flex;
  const _Col(this.label, this.flex);
}

/// Lista em linhas separadas por filetes, no lugar de cartões.
/// Em tela larga vira tabela com cabeçalho; em tela estreita cada linha empilha seus campos.
class _Ledger extends StatelessWidget {
  final List<_Col> columns;
  final List<List<Widget?>> rows;
  final Color color;
  const _Ledger({required this.columns, required this.rows, required this.color});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth >= 860;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (wide)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(children: [
                for (final col in columns)
                  Expanded(
                    flex: col.flex,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 18),
                      child: Text(col.label.toUpperCase(), style: alnText(9.5, weight: FontWeight.w800, color: color, spacing: 1.2)),
                    ),
                  ),
              ]),
            ),
          for (final (ri, row) in rows.indexed)
            ImobReveal(
              delayMs: 70 * (ri % 6),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(border: Border(top: BorderSide(color: kAlnBorder))),
                child: wide
                    ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        for (final (ci, col) in columns.indexed)
                          Expanded(
                            flex: col.flex,
                            child: Padding(padding: const EdgeInsets.only(right: 18), child: row[ci] ?? const SizedBox.shrink()),
                          ),
                      ])
                    : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (row[0] != null) row[0]!,
                        for (var ci = 1; ci < columns.length; ci++)
                          if (row[ci] != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(columns[ci].label.toUpperCase(),
                                    style: alnText(9.5, weight: FontWeight.w800, color: color, spacing: 1.2)),
                                const SizedBox(height: 3),
                                row[ci]!,
                              ]),
                            ),
                      ]),
              ),
            ),
          Container(height: 1, color: kAlnBorder),
        ]);
      });
}

Widget? _body(String text, {Color color = Colors.white70, IconData? icon, Color? iconColor}) {
  if (text.trim().isEmpty) return null;
  final t = Text(text, style: alnText(12.5, color: color).copyWith(height: 1.45));
  if (icon == null) return t;
  return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, size: 14, color: iconColor)),
    const SizedBox(width: 7),
    Expanded(child: t),
  ]);
}

// ───────────────────────────── 3 · Segmentos ─────────────────────────────

class _Segments extends StatelessWidget {
  final List<ImobSegment> items;
  const _Segments({required this.items});

  @override
  Widget build(BuildContext context) => _Ledger(
        color: _kGood,
        columns: const [_Col('Segmento', 3), _Col('Tamanho e ticket', 3), _Col('Dor principal', 4), _Col('Como alcançar', 3)],
        rows: [
          for (final s in items)
            [
              Text(s.nome, style: alnText(16, weight: FontWeight.w800)),
              (s.quantidade.isEmpty && s.ticket.isEmpty)
                  ? null
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (s.quantidade.isNotEmpty)
                        ImobGradientText(s.quantidade, colors: const [Colors.white, _kGood], style: alnText(18, weight: FontWeight.w900)),
                      if (s.ticket.isNotEmpty) Text(s.ticket, style: alnText(12.5, color: Colors.white60)),
                    ]),
              _body(s.dorPrincipal, icon: Icons.local_fire_department_rounded, iconColor: _kBad),
              _body(s.canal, icon: Icons.campaign_outlined, iconColor: kAlnTextSec),
            ],
        ],
      );
}

// ───────────────────────────── 4 · Jornada ─────────────────────────────

class _Journey extends StatefulWidget {
  final List<ImobJourneyStage> stages;
  const _Journey({required this.stages});

  @override
  State<_Journey> createState() => _JourneyState();
}

class _JourneyState extends State<_Journey> {
  int _sel = 0;

  int _level(ImobJourneyStage s) => {'baixa': 1, 'media': 2, 'alta': 3}[s.intensidadeIa] ?? 0;

  @override
  Widget build(BuildContext context) {
    final stages = widget.stages;
    final sel = _sel.clamp(0, stages.length - 1);
    final stage = stages[sel];
    final color = _kStageColors[stage.etapa] ?? kImobAccent;

    final track = SizedBox(
      height: 112,
      child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: _TrackPainter(stages.length, sel, [for (final s in stages) _kStageColors[s.etapa] ?? kImobAccent]))),
        Row(children: [
          for (var i = 0; i < stages.length; i++)
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => setState(() => _sel = i),
                child: Column(children: [
                  const SizedBox(height: 4),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    width: i == sel ? 46 : 36,
                    height: i == sel ? 46 : 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: (_kStageColors[stages[i].etapa] ?? kImobAccent).withValues(alpha: i == sel ? 1 : 0.22),
                      border: Border.all(color: _kStageColors[stages[i].etapa] ?? kImobAccent, width: 2),
                      boxShadow: i == sel
                          ? [BoxShadow(color: (_kStageColors[stages[i].etapa] ?? kImobAccent).withValues(alpha: 0.55), blurRadius: 22, spreadRadius: 2)]
                          : null,
                    ),
                    child: Text('${i + 1}', style: alnText(15, weight: FontWeight.w900, color: i == sel ? Colors.black : Colors.white)),
                  ),
                  const SizedBox(height: 8),
                  Text(stages[i].titulo,
                      style: alnText(13, weight: i == sel ? FontWeight.w900 : FontWeight.w600, color: i == sel ? Colors.white : kAlnTextSec)),
                  const SizedBox(height: 5),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (var k = 1; k <= 3; k++)
                      Container(
                        width: 7,
                        height: 7,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: k <= _level(stages[i]) ? _kAi : kAlnBorder,
                          boxShadow: k <= _level(stages[i]) ? [BoxShadow(color: _kAi.withValues(alpha: 0.7), blurRadius: 6)] : null,
                        ),
                      ),
                  ]),
                ]),
              ),
            ),
        ]),
      ]),
    );

    final detail = AnimatedSwitcher(
      duration: const Duration(milliseconds: 320),
      transitionBuilder: (child, anim) => FadeTransition(
        opacity: anim,
        child: SlideTransition(position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(anim), child: child),
      ),
      child: KeyedSubtree(key: ValueKey(stage.etapa), child: _StageDetail(stage: stage, color: color)),
    );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      track,
      const SizedBox(height: 28),
      detail,
    ]);
  }
}

class _TrackPainter extends CustomPainter {
  final int count, sel;
  final List<Color> colors;
  _TrackPainter(this.count, this.sel, this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    if (count < 2) return;
    final slot = size.width / count;
    final y = 4 + 23.0;
    final x0 = slot / 2, x1 = size.width - slot / 2;
    canvas.drawLine(Offset(x0, y), Offset(x1, y), Paint()..strokeWidth = 2..color = kAlnBorder);
    final xs = x0 + (x1 - x0) * sel / (count - 1);
    final rect = Rect.fromPoints(Offset(x0, y), Offset(math.max(xs, x0 + 1), y)).inflate(1);
    canvas.drawLine(
      Offset(x0, y),
      Offset(xs, y),
      Paint()
        ..strokeWidth = 3
        ..shader = LinearGradient(colors: colors.sublist(0, sel + 1).length < 2 ? [colors.first, colors.first] : colors.sublist(0, sel + 1)).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _TrackPainter old) => old.sel != sel || old.count != count;
}

class _StageDetail extends StatelessWidget {
  final ImobJourneyStage stage;
  final Color color;
  const _StageDetail({required this.stage, required this.color});

  @override
  Widget build(BuildContext context) {
    Widget block(String label, Widget child, Color c) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: alnText(9.5, weight: FontWeight.w800, color: c, spacing: 1.3)),
          const SizedBox(height: 6),
          child,
        ]);

    final left = <Widget>[
      if (stage.hoje.isNotEmpty) block('COMO FUNCIONA HOJE', Text(stage.hoje, style: alnText(14, color: Colors.white70).copyWith(height: 1.5)), kAlnTextSec),
      if (stage.perda.isNotEmpty)
        block('ONDE SE PERDE DINHEIRO OU TEMPO', _body(stage.perda, icon: Icons.trending_down_rounded, iconColor: _kBad)!, _kBad),
      if (stage.pontosDeContato.isNotEmpty)
        block(
          'PONTOS DE CONTATO',
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in stage.pontosDeContato)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), border: Border.all(color: color.withValues(alpha: 0.5))),
                child: Text(p, style: alnText(11.5, weight: FontWeight.w600)),
              ),
          ]),
          color,
        ),
    ];

    final ai = Container(
      padding: const EdgeInsets.fromLTRB(20, 4, 0, 4),
      decoration: const BoxDecoration(border: Border(left: BorderSide(color: _kAi, width: 3))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.auto_awesome_rounded, size: 16, color: _kAi),
          const SizedBox(width: 8),
          Text('ONDE A IA PODE ENTRAR', style: alnText(10.5, weight: FontWeight.w900, color: _kAi, spacing: 1.4)),
          const Spacer(),
          if (kImobAiIntensities[stage.intensidadeIa] != null)
            Text('intensidade ${kImobAiIntensities[stage.intensidadeIa]!.toLowerCase()}', style: alnText(11, color: kAlnTextSec)),
        ]),
        const SizedBox(height: 12),
        if (stage.iaEntra.isEmpty) Text('Sem sugestões para esta etapa ainda.', style: alnText(12.5, color: kAlnTextSec)),
        for (final a in stage.iaEntra)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(padding: EdgeInsets.only(top: 3), child: Icon(Icons.bolt_rounded, size: 15, color: _kAi)),
              const SizedBox(width: 8),
              Expanded(child: Text(a, style: alnText(14, weight: FontWeight.w600).copyWith(height: 1.45))),
            ]),
          ),
        if (stage.kpi.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(children: [
            const Icon(Icons.speed_rounded, size: 15, color: _kGood),
            const SizedBox(width: 6),
            Flexible(child: Text('KPI: ${stage.kpi}', style: alnText(12.5, weight: FontWeight.w700, color: _kGood))),
          ]),
        ],
      ]),
    );

    return LayoutBuilder(builder: (context, c) {
      final leftCol = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (i, w) in left.indexed) Padding(padding: EdgeInsets.only(bottom: i == left.length - 1 ? 0 : 20), child: w),
      ]);
      if (c.maxWidth >= 820) {
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 5, child: leftCol),
          const SizedBox(width: 40),
          Expanded(flex: 6, child: ai),
        ]);
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [leftCol, const SizedBox(height: 24), ai]);
    });
  }
}

// ───────────────────────────── 5 · Players ─────────────────────────────

class _Players extends StatelessWidget {
  final List<ImobPlayer> items;
  const _Players({required this.items});

  @override
  Widget build(BuildContext context) => _Ledger(
        color: _kAmber,
        columns: const [_Col('Player', 3), _Col('Força', 3), _Col('Fraqueza', 3), _Col('Brecha', 3)],
        rows: [
          for (final p in items)
            [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.nome, style: alnText(16, weight: FontWeight.w800)),
                if (p.tipo.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(p.tipo.toUpperCase(), style: alnText(9.5, weight: FontWeight.w800, color: kImobAccent, spacing: 1)),
                  ),
                if (p.preco.isNotEmpty)
                  Padding(padding: const EdgeInsets.only(top: 4), child: Text(p.preco, style: alnText(12, color: kAlnTextSec))),
              ]),
              _body(p.forca, icon: Icons.add_circle_outline_rounded, iconColor: _kGood),
              _body(p.fraqueza, icon: Icons.remove_circle_outline_rounded, iconColor: _kBad),
              _body(p.brecha, color: Colors.white, icon: Icons.lightbulb_rounded, iconColor: kImobAccent),
            ],
        ],
      );
}

// ───────────────────────────── 6 · Tendências e regulação ─────────────────────────────

class _Trends extends StatelessWidget {
  final List<String> trends, rules;
  const _Trends({required this.trends, required this.rules});

  Widget _list(String title, IconData icon, Color color, List<String> items) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Text(title, style: alnText(12, weight: FontWeight.w900, color: color, spacing: 1.5)),
        ]),
        const SizedBox(height: 14),
        if (items.isEmpty) Text('—', style: alnText(13, color: kAlnTextSec)),
        for (final (i, t) in items.indexed)
          ImobReveal(
            delayMs: 60 * (i % 6),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.only(top: 7, right: 12),
                  decoration: BoxDecoration(shape: BoxShape.circle, color: color, boxShadow: [BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 8)]),
                ),
                Expanded(child: Text(t, style: alnText(14, color: Colors.white70).copyWith(height: 1.5))),
              ]),
            ),
          ),
      ]);

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final a = _list('TENDÊNCIAS', Icons.north_east_rounded, kImobAccent, trends);
        final b = _list('REGULAÇÃO', Icons.gavel_rounded, _kAmber, rules);
        if (c.maxWidth < 700) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: 20), b]);
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: a),
          const SizedBox(width: 48),
          Expanded(child: b),
        ]);
      });
}

// ───────────────────────────── 7 · Teses e perguntas ─────────────────────────────

class _Theses extends StatelessWidget {
  final ImobMarketMap map;
  const _Theses({required this.map});

  @override
  Widget build(BuildContext context) {
    final theses = [
      for (final (i, (k, label)) in kImobThesisKeys.indexed)
        if ((map.teses[k] ?? '').isNotEmpty) (i + 1, label, map.teses[k]!),
    ];
    final questions = [
      for (final (k, label) in kImobQuestionKeys)
        if ((map.perguntas[k] ?? '').isNotEmpty) (label, map.perguntas[k]!),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (idx, (n, label, text)) in theses.indexed)
        ImobReveal(
          delayMs: 90 * idx,
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(
                width: 44,
                child: Column(children: [
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: _kPink, width: 2),
                      color: _kPink.withValues(alpha: 0.14),
                    ),
                    child: Text('$n', style: alnText(14, weight: FontWeight.w900, color: _kPink)),
                  ),
                  if (idx < theses.length - 1)
                    Expanded(child: Container(width: 2, margin: const EdgeInsets.symmetric(vertical: 4), color: _kPink.withValues(alpha: 0.25))),
                ]),
              ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: idx < theses.length - 1 ? 22 : 0, top: 4),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(label.toUpperCase(), style: alnText(10.5, weight: FontWeight.w900, color: _kPink, spacing: 1.4)),
                    const SizedBox(height: 4),
                    Text(text, style: alnText(16, weight: FontWeight.w600).copyWith(height: 1.45)),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      if (questions.isNotEmpty) ...[
        const SizedBox(height: 40),
        Text('AS PERGUNTAS QUE VALIDAM O MERCADO', style: alnText(11, weight: FontWeight.w900, color: kAlnTextSec, spacing: 1.6)),
        const SizedBox(height: 10),
        for (final (label, answer) in questions)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: kAlnBorder))),
            child: LayoutBuilder(builder: (context, c) {
              final q = Text(label, style: alnText(14, weight: FontWeight.w800, color: kImobAccent));
              final a = Text(answer, style: alnText(13.5, color: Colors.white70).copyWith(height: 1.5));
              if (c.maxWidth < 700) return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [q, const SizedBox(height: 6), a]);
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 3, child: Padding(padding: const EdgeInsets.only(right: 24), child: q)),
                Expanded(flex: 7, child: a),
              ]);
            }),
          ),
      ],
    ]);
  }
}

// ───────────────────────────── Fontes ─────────────────────────────

class _Sources extends StatefulWidget {
  final List<ImobSource> items;
  const _Sources({required this.items});

  @override
  State<_Sources> createState() => _SourcesState();
}

class _SourcesState extends State<_Sources> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(height: 1, margin: const EdgeInsets.only(bottom: 12), color: kAlnBorder),
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Expanded(child: Text('FONTES', style: alnText(10.5, weight: FontWeight.w900, color: kAlnTextSec, spacing: 1.6))),
              AnimatedRotation(
                turns: _open ? 0.25 : 0,
                duration: const Duration(milliseconds: 200),
                child: const Icon(Icons.keyboard_arrow_right_rounded, size: 24, color: kAlnTextSec),
              ),
            ]),
          ),
        ),
        if (_open) const SizedBox(height: 10),
        if (_open)
        for (final f in widget.items)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(padding: EdgeInsets.only(top: 2), child: Icon(Icons.link_rounded, size: 13, color: kAlnTextSec)),
              const SizedBox(width: 8),
              Expanded(
                child: SelectableText(
                  [f.titulo, f.ano, f.url].where((e) => e.isNotEmpty).join(' · '),
                  style: alnText(11.5, color: kAlnTextSec),
                ),
              ),
            ]),
          ),
      ]);
}
