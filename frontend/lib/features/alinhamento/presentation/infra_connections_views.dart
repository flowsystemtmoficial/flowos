import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/business_layers.dart';
import '../data/infra_connections.dart';
import 'alinhamento_theme.dart';
import 'infra_workspace_config.dart';

/// Cores das camadas (as mesmas das telas de camada).
const kConnLayerColors = {
  'dados': Color(0xFF38BDF8),
  'inteligencia': Color(0xFFA78BFA),
  'orquestracao': Color(0xFFF59E0B),
  'interface': Color(0xFF34D399),
  'governanca': Color(0xFFF472B6),
};

const _kOk = Color(0xFF34D399);
const _kWarn = Color(0xFFFBBF24);
const _kBad = Color(0xFFF87171);

IconData _layerIcon(String id) => kInfraLayers.firstWhere((l) => l.$1 == id).$3;

Color _flowColor(FlowState s) => switch (s) {
      FlowState.ok => _kOk,
      FlowState.parcial => _kWarn,
      FlowState.rompido => _kBad,
    };

Color _statusColor(String status) => switch (status) {
      'ativo' => _kOk,
      'pausado' => _kWarn,
      _ => kAlnTextSec,
    };

/// Ponto em [t] (0..1) ao longo do caminho.
Offset? _pointAt(Path path, double t) {
  final metric = path.computeMetrics().firstOrNull;
  return metric?.getTangentForOffset(metric.length * t)?.position;
}

void _arrow(Canvas canvas, Path path, Color color) {
  final metric = path.computeMetrics().firstOrNull;
  if (metric == null) return;
  final end = metric.getTangentForOffset(metric.length);
  if (end == null) return;
  final dir = end.vector / end.vector.distance;
  final side = Offset(-dir.dy, dir.dx);
  final tip = end.position;
  canvas.drawPath(
    Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(tip.dx - dir.dx * 9 + side.dx * 5, tip.dy - dir.dy * 9 + side.dy * 5)
      ..lineTo(tip.dx - dir.dx * 9 - side.dx * 5, tip.dy - dir.dy * 9 - side.dy * 5)
      ..close(),
    Paint()..color = color,
  );
}

void _dashed(Canvas canvas, Path path, Paint paint) {
  for (final metric in path.computeMetrics()) {
    for (var d = 0.0; d < metric.length; d += 12) {
      canvas.drawPath(metric.extractPath(d, math.min(d + 7, metric.length)), paint);
    }
  }
}

/// Anima os pontos que correm pelas ligações.
mixin _Pulse<T extends StatefulWidget> on State<T>, SingleTickerProviderStateMixin<T> {
  late final AnimationController pulse;

  @override
  void initState() {
    super.initState();
    pulse = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();
  }

  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }
}

// ───────────────────────────── Aba Sistema ─────────────────────────────

class InfraSystemView extends StatefulWidget {
  final InfraGraph graph;
  final ValueChanged<String> onOpenLayer;
  final VoidCallback onOpenModules;
  const InfraSystemView({super.key, required this.graph, required this.onOpenLayer, required this.onOpenModules});

  @override
  State<InfraSystemView> createState() => _SystemState();
}

class _SystemState extends State<InfraSystemView> with SingleTickerProviderStateMixin, _Pulse {
  @override
  Widget build(BuildContext context) {
    final graph = widget.graph;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 96), children: [
      LayoutBuilder(builder: (context, box) {
        final narrow = box.maxWidth < 640;
        final canvas = Size(narrow ? 380 : 780, narrow ? 540 : 520);
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: canvas.width),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox.fromSize(size: canvas, child: _diagram(canvas, narrow)),
            ),
          ),
        );
      }),
      const SizedBox(height: 10),
      const Wrap(alignment: WrapAlignment.center, spacing: 16, runSpacing: 6, children: [
        _Legend(_kOk, 'Fluindo: ativas e ligadas'),
        _Legend(_kWarn, 'Parcial: falta ativar ou ligar'),
        _Legend(_kBad, 'Rompido: uma ponta vazia'),
      ]),
      const SizedBox(height: 16),
      _diagnosis(graph),
    ]);
  }

  Widget _diagram(Size canvas, bool narrow) {
    final graph = widget.graph;
    final nodeW = narrow ? 152.0 : 232.0;
    const nodeH = 134.0;
    final side = narrow ? 14.0 : 40.0;
    final left = side, right = canvas.width - side - nodeW;
    const top = 62.0;
    final bottom = canvas.height - 62 - nodeH;
    final rects = {
      'dados': Rect.fromLTWH(left, top, nodeW, nodeH),
      'inteligencia': Rect.fromLTWH(right, top, nodeW, nodeH),
      'orquestracao': Rect.fromLTWH(right, bottom, nodeW, nodeH),
      'interface': Rect.fromLTWH(left, bottom, nodeW, nodeH),
    };
    final edges = <(Offset, Offset, FlowState, String)>[];
    for (final (a, b, verb) in kInfraCycle) {
      final ra = rects[a]!, rb = rects[b]!;
      final (from, to) = switch (a) {
        'dados' => (ra.centerRight, rb.centerLeft),
        'inteligencia' => (ra.bottomCenter, rb.topCenter),
        'orquestracao' => (ra.centerLeft, rb.centerRight),
        _ => (ra.topCenter, rb.bottomCenter),
      };
      edges.add((from, to, graph.flow(a, b), verb));
    }
    final gov = graph.health['governanca']!;
    final modules = graph.nodes.where((n) => n.isModule).toList();

    return Stack(children: [
      Positioned.fill(
        child: AnimatedBuilder(
          animation: pulse,
          builder: (context, _) => CustomPaint(painter: _CyclePainter(edges, gov.state, pulse.value)),
        ),
      ),
      for (final (from, to, state, verb) in edges)
        Positioned(
          left: (from.dx + to.dx) / 2 - 40,
          top: (from.dy + to.dy) / 2 - 11,
          width: 80,
          height: 22,
          child: Center(child: _Pill(verb, _flowColor(state))),
        ),
      for (final e in rects.entries) Positioned.fromRect(rect: e.value, child: _layerCard(e.key, narrow)),
      Positioned(
        top: 2,
        left: 0,
        right: 0,
        child: Center(
          child: _Hub(
            icon: _layerIcon('governanca'),
            color: kConnLayerColors['governanca']!,
            title: narrow ? 'Governança' : 'Governança · mede e protege',
            detail: '${gov.activeItems + gov.activeModules} ativos · ${graph.linksOfLayer('governanca')} ligações',
            onTap: () => widget.onOpenLayer('governanca'),
          ),
        ),
      ),
      Positioned(
        bottom: 2,
        left: 0,
        right: 0,
        child: Center(
          child: _Hub(
            icon: Icons.extension_rounded,
            color: kAlnPrimary,
            title: 'Banco de Módulos',
            detail: '${modules.length} encaixados · ${modules.where((m) => m.isActive).length} ativos',
            onTap: widget.onOpenModules,
          ),
        ),
      ),
    ]);
  }

  Widget _layerCard(String id, bool narrow) {
    final spec = layerSpec(id);
    final h = widget.graph.health[id]!;
    final color = kConnLayerColors[id]!;
    final (stateLabel, stateColor) = switch (h.state) {
      LayerState.viva => ('Viva', _kOk),
      LayerState.planejada => ('Parada', _kWarn),
      LayerState.vazia => ('Vazia', _kBad),
    };
    return Material(
      color: Color.alphaBlend(color.withValues(alpha: 0.10), kAlnSurface),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: color.withValues(alpha: h.state == LayerState.vazia ? 0.3 : 0.8), width: 1.4),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => widget.onOpenLayer(id),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(_layerIcon(id), size: 18, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(spec.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(narrow ? 13 : 15, weight: FontWeight.w900)),
              ),
              Container(width: 8, height: 8, decoration: BoxDecoration(color: stateColor, shape: BoxShape.circle)),
            ]),
            const SizedBox(height: 2),
            Text('${spec.purpose} · $stateLabel', style: alnText(11, color: kAlnTextSec)),
            const Spacer(),
            Text('${h.activeItems}/${h.items} itens ativos', maxLines: 1, style: alnText(11.5, weight: FontWeight.w700)),
            Text('${h.modules} módulos', style: alnText(11, color: kAlnTextSec)),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: h.checklist == 0 ? 0 : h.covered / h.checklist,
              minHeight: 4,
              borderRadius: BorderRadius.circular(4),
              color: color,
              backgroundColor: kAlnBorder,
            ),
            const SizedBox(height: 3),
            Text('Checklist ${h.covered}/${h.checklist}', style: alnText(10.5, color: kAlnTextSec)),
          ]),
        ),
      ),
    );
  }

  Widget _diagnosis(InfraGraph graph) {
    final b = graph.bottleneck;
    final loose = graph.loose;
    final unmet = graph.unmetNeeds;
    final color = b == null ? _kOk : _kWarn;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Row(children: [
          Icon(b == null ? Icons.check_circle_rounded : Icons.warning_amber_rounded, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(b == null ? 'Ciclo fechado' : 'Gargalo nº 1: ${b.title}', style: alnText(14, weight: FontWeight.w800)),
              Text(b == null ? 'Todas as camadas estão vivas e ligadas. Próximo passo: medir na Governança.' : b.action,
                  style: alnText(12, color: kAlnTextSec)),
            ]),
          ),
          if (b != null) TextButton(onPressed: () => widget.onOpenLayer(b.layer), child: const Text('Abrir camada')),
        ]),
      ),
      if (loose.isNotEmpty) ...[
        const SizedBox(height: 14),
        Text('PEÇAS SOLTAS (${loose.length}) · ativas sem ligação',
            style: alnText(11.5, weight: FontWeight.w800, color: kAlnTextSec, spacing: 1.1)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final n in loose.take(20)) _Pill(n.name, kConnLayerColors[n.layer]!),
          if (loose.length > 20) _Pill('+${loose.length - 20}', kAlnTextSec),
        ]),
      ],
      if (unmet.isNotEmpty) ...[
        const SizedBox(height: 14),
        Text('MÓDULOS SEM QUEM ENTREGUE (${unmet.length})',
            style: alnText(11.5, weight: FontWeight.w800, color: kAlnTextSec, spacing: 1.1)),
        const SizedBox(height: 8),
        for (final (node, need) in unmet.take(10))
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text('• ${node.name} precisa de "$need"', style: alnText(12, color: kAlnTextSec)),
          ),
      ],
    ]);
  }
}

class _CyclePainter extends CustomPainter {
  final List<(Offset, Offset, FlowState, String)> edges;
  final LayerState governance;
  final double t;
  _CyclePainter(this.edges, this.governance, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final gov = kConnLayerColors['governanca']!;
    final ring = Path()
      ..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(3, 20, size.width - 3, size.height - 20), const Radius.circular(28)));
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = gov.withValues(alpha: governance == LayerState.viva ? 0.8 : 0.4);
    if (governance == LayerState.viva) {
      canvas.drawPath(ring, ringPaint);
    } else {
      _dashed(canvas, ring, ringPaint);
    }

    for (final (from, to, state, _) in edges) {
      final color = _flowColor(state);
      final path = Path()
        ..moveTo(from.dx, from.dy)
        ..lineTo(to.dx, to.dy);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = color.withValues(alpha: 0.75);
      if (state == FlowState.rompido) {
        _dashed(canvas, path, paint);
      } else {
        canvas.drawPath(path, paint);
      }
      _arrow(canvas, path, color);
      if (state != FlowState.ok) continue;
      for (var i = 0; i < 3; i++) {
        final p = _pointAt(path, (t + i / 3) % 1);
        if (p == null) continue;
        canvas.drawCircle(p, 6, Paint()..color = color.withValues(alpha: 0.25));
        canvas.drawCircle(p, 3, Paint()..color = Colors.white);
      }
    }
  }

  @override
  bool shouldRepaint(_CyclePainter old) => true;
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  const _Legend(this.color, this.label);

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 14, height: 3, color: color),
        const SizedBox(width: 6),
        Text(label, style: alnText(11, color: kAlnTextSec)),
      ]);
}

class _Pill extends StatelessWidget {
  final String text;
  final Color color;
  const _Pill(this.text, this.color);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: Color.alphaBlend(color.withValues(alpha: 0.14), kAlnBackground),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: alnText(10.5, weight: FontWeight.w700, color: color)),
      );
}

class _Hub extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title, detail;
  final VoidCallback onTap;
  const _Hub({required this.icon, required this.color, required this.title, required this.detail, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: Color.alphaBlend(color.withValues(alpha: 0.14), kAlnSurface),
        shape: StadiumBorder(side: BorderSide(color: color.withValues(alpha: 0.8))),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, style: alnText(11.5, weight: FontWeight.w800)),
                Text(detail, style: alnText(10, color: kAlnTextSec)),
              ]),
            ]),
          ),
        ),
      );
}

// ───────────────────────────── Aba Ligações ─────────────────────────────

const _kColW = 210.0, _kColGap = 76.0, _kNodeH = 48.0, _kRowGap = 12.0, _kHeadH = 44.0, _kPad = 24.0;

class InfraLinksView extends StatefulWidget {
  final InfraGraph graph;
  final bool saving;

  /// Recebe a lista completa de ligações já com a mudança.
  final Future<void> Function(List<InfraLink> links) onSave;
  final VoidCallback onPrompt;
  final ValueChanged<String> onOpenLayer;
  const InfraLinksView({
    super.key,
    required this.graph,
    required this.saving,
    required this.onSave,
    required this.onPrompt,
    required this.onOpenLayer,
  });

  @override
  State<InfraLinksView> createState() => _LinksState();
}

class _LinksState extends State<InfraLinksView> with SingleTickerProviderStateMixin, _Pulse {
  final _transform = TransformationController();
  bool _fitted = false;
  String? _selected, _linkingFrom, _journey;
  int _step = 0;
  Timer? _timer;

  InfraGraph get _graph => widget.graph;

  @override
  void dispose() {
    _timer?.cancel();
    _transform.dispose();
    super.dispose();
  }

  void _snack(String msg) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  void _playJourney(String? name) {
    _timer?.cancel();
    setState(() {
      _journey = name;
      _selected = null;
      _linkingFrom = null;
      _step = 0;
    });
    if (name == null) return;
    _timer = Timer.periodic(const Duration(milliseconds: 1100), (timer) {
      if (!mounted || _step >= _graph.journeySteps(name).length - 1) return timer.cancel();
      setState(() => _step++);
    });
  }

  Future<void> _tapNode(InfraMapNode node) async {
    final from = _linkingFrom == null ? null : _graph.node(_linkingFrom!);
    if (from == null) {
      _timer?.cancel();
      setState(() {
        _journey = null;
        _selected = _selected == node.id ? null : node.id;
      });
      return;
    }
    if (from.id == node.id) return setState(() => _linkingFrom = null);
    if (from.isModule && node.isModule) {
      return _snack('Módulo com módulo se liga sozinho, pelo que um entrega e o outro precisa.');
    }
    final current = _graph.links.where((l) => l.from == from.id && l.to == node.id).firstOrNull;
    final link = await showDialog<InfraLink>(
      context: context,
      builder: (_) => _LinkDialog(from: from, to: node, journeys: _graph.journeys, current: current),
    );
    if (link == null || !mounted) return;
    setState(() {
      _linkingFrom = null;
      _selected = from.id;
    });
    await widget.onSave([
      for (final l in _graph.links)
        if (!l.sameEnds(link)) l,
      link,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final columns = [
      for (final spec in bizLayers) _graph.nodes.where((n) => n.layer == spec.id).toList(),
    ];
    final rows = columns.fold<int>(1, (m, c) => math.max(m, c.length));
    final size = Size(
      _kPad * 2 + columns.length * _kColW + (columns.length - 1) * _kColGap,
      _kPad * 2 + _kHeadH + rows * (_kNodeH + _kRowGap),
    );
    final rects = <String, Rect>{
      for (var c = 0; c < columns.length; c++)
        for (var r = 0; r < columns[c].length; r++)
          columns[c][r].id:
              Rect.fromLTWH(_kPad + c * (_kColW + _kColGap), _kPad + _kHeadH + r * (_kNodeH + _kRowGap), _kColW, _kNodeH),
    };

    final journey = _journey != null && _graph.journeys.contains(_journey) ? _journey : null;
    final selected = _selected == null ? null : _graph.node(_selected!);
    final Set<InfraLink> lit = journey != null
        ? _graph.journeySteps(journey).take(_step + 1).toSet()
        : selected != null
            ? _graph.pathOf(selected.id)
            : <InfraLink>{};
    final focused = journey != null || selected != null;
    final litNodes = {
      if (selected != null) selected.id,
      for (final l in lit) ...[l.from, l.to],
    };

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _toolbar(journey),
      if (_linkingFrom != null) _linkingBanner(),
      Expanded(
        child: _graph.nodes.isEmpty
            ? Center(child: Text('Cadastre itens nas camadas para ligar uma peça à outra.', style: alnText(13, color: kAlnTextSec)))
            : LayoutBuilder(builder: (context, box) {
                if (!_fitted) {
                  _fitted = true;
                  final scale = (box.maxWidth / size.width).clamp(0.55, 1.0);
                  _transform.value = Matrix4.identity()..scaleByDouble(scale, scale, 1, 1);
                }
                return InteractiveViewer(
                  transformationController: _transform,
                  constrained: false,
                  minScale: 0.3,
                  maxScale: 2,
                  boundaryMargin: const EdgeInsets.all(240),
                  child: SizedBox.fromSize(
                    size: size,
                    child: Stack(children: [
                      Positioned.fill(
                        child: AnimatedBuilder(
                          animation: pulse,
                          builder: (context, _) => CustomPaint(
                            painter: _LinksPainter(_graph, rects, lit, focused, pulse.value),
                          ),
                        ),
                      ),
                      for (var c = 0; c < bizLayers.length; c++)
                        Positioned(
                          left: _kPad + c * (_kColW + _kColGap),
                          top: _kPad,
                          width: _kColW,
                          child: _columnHead(bizLayers[c]),
                        ),
                      for (final n in _graph.nodes)
                        Positioned.fromRect(
                          rect: rects[n.id]!,
                          child: _node(n, dim: focused && !litNodes.contains(n.id) && _linkingFrom == null),
                        ),
                    ]),
                  ),
                );
              }),
      ),
      if (selected != null && _linkingFrom == null) _details(selected),
    ]);
  }

  Widget _toolbar(String? journey) {
    final journeys = _graph.journeys;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: kConnLayerColors['inteligencia'], foregroundColor: Colors.black),
          onPressed: widget.saving ? null : widget.onPrompt,
          icon: const Icon(Icons.auto_awesome_rounded, size: 18),
          label: const Text('Gerar prompt de IA'),
        ),
        const SizedBox(height: 8),
        if (journeys.isEmpty)
          Text('Toque numa peça para ligar. Dê um nome de jornada à ligação (ex.: "Lead chega") para animar o caminho.',
              style: alnText(11.5, color: kAlnTextSec))
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              Text('Jornadas  ', style: alnText(11.5, weight: FontWeight.w800, color: kAlnTextSec)),
              for (final j in journeys)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(journey == j ? Icons.stop_rounded : Icons.play_arrow_rounded, size: 16),
                    showCheckmark: false,
                    label: Text(j),
                    selected: journey == j,
                    onSelected: (on) => _playJourney(on ? j : null),
                  ),
                ),
            ]),
          ),
      ]),
    );
  }

  Widget _linkingBanner() => Container(
        color: kAlnPrimary.withValues(alpha: 0.18),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(children: [
          Expanded(
            child: Text('Toque no destino de "${_graph.node(_linkingFrom!)?.name ?? ''}"',
                style: alnText(12.5, weight: FontWeight.w700)),
          ),
          TextButton(onPressed: () => setState(() => _linkingFrom = null), child: const Text('Cancelar')),
        ]),
      );

  Widget _columnHead(BizLayerSpec spec) {
    final color = kConnLayerColors[spec.id]!;
    return InkWell(
      onTap: () => widget.onOpenLayer(spec.id),
      child: Row(children: [
        Icon(_layerIcon(spec.id), size: 18, color: color),
        const SizedBox(width: 8),
        Text(spec.name.toUpperCase(), style: alnText(12, weight: FontWeight.w900, color: color, spacing: 1.1)),
      ]),
    );
  }

  Widget _node(InfraMapNode n, {required bool dim}) {
    final color = kConnLayerColors[n.layer]!;
    final strong = n.id == _selected || n.id == _linkingFrom;
    return Opacity(
      opacity: dim ? 0.25 : 1,
      child: Material(
        color: Color.alphaBlend(color.withValues(alpha: strong ? 0.28 : 0.09), kAlnSurface),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: color.withValues(alpha: strong ? 1 : 0.45), width: strong ? 2 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => _tapNode(n),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(children: [
              if (n.isModule)
                Icon(Icons.extension_rounded, size: 14, color: _statusColor(n.status))
              else
                Container(width: 8, height: 8, decoration: BoxDecoration(color: _statusColor(n.status), shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Expanded(child: Text(n.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: alnText(11.5, weight: FontWeight.w700))),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _details(InfraMapNode node) {
    final links = _graph.allLinks.where((l) => l.from == node.id || l.to == node.id).toList();
    return Container(
      constraints: const BoxConstraints(maxHeight: 220),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: const BoxDecoration(color: kAlnSurface, border: Border(top: BorderSide(color: kAlnBorder))),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text('${node.name} · ${layerSpec(node.layer).name}', style: alnText(13.5, weight: FontWeight.w900)),
          FilledButton.icon(
            onPressed: widget.saving ? null : () => setState(() => _linkingFrom = node.id),
            icon: const Icon(Icons.add_link_rounded, size: 16),
            label: const Text('Ligar a…'),
          ),
          TextButton(
            onPressed: () => widget.onOpenLayer(node.layer),
            child: const Text('Abrir camada'),
          ),
        ]),
        const SizedBox(height: 6),
        Flexible(
          child: ListView(shrinkWrap: true, children: [
            if (links.isEmpty) Text('Peça solta: nada ligado ainda.', style: alnText(12, color: _kWarn)),
            for (final l in links) _linkRow(node, l),
          ]),
        ),
      ]),
    );
  }

  Widget _linkRow(InfraMapNode node, InfraLink l) {
    final out = l.from == node.id;
    final other = _graph.node(out ? l.to : l.from)!;
    final manual = _graph.links.contains(l);
    final extra = [
      if (l.label.isNotEmpty) l.label,
      if (l.journeys.isNotEmpty) l.journeys.join(', '),
      if (l.ai) 'IA',
      if (!manual) 'automática',
    ].join(' · ');
    return Row(children: [
      Icon(out ? Icons.north_east_rounded : Icons.south_west_rounded, size: 14, color: kConnLayerColors[other.layer]),
      const SizedBox(width: 8),
      Expanded(
        child: Text('${out ? 'Entrega para' : 'Recebe de'} ${other.name}${extra.isEmpty ? '' : '  ($extra)'}',
            style: alnText(12, color: kAlnTextSec)),
      ),
      if (manual)
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: 'Remover ligação',
          onPressed: widget.saving ? null : () => widget.onSave(_graph.links.where((x) => !x.sameEnds(l)).toList()),
          icon: const Icon(Icons.link_off_rounded, size: 16, color: kAlnTextSec),
        ),
    ]);
  }
}

class _LinksPainter extends CustomPainter {
  final InfraGraph graph;
  final Map<String, Rect> rects;
  final Set<InfraLink> lit;
  final bool focused;
  final double t;
  _LinksPainter(this.graph, this.rects, this.lit, this.focused, this.t);

  Path _path(Rect a, Rect b) {
    // Mesma coluna: laço pela direita. Para a frente: direita → esquerda. Para trás: o inverso.
    if ((a.left - b.left).abs() < 1) {
      final from = a.centerRight, to = b.centerRight;
      return Path()
        ..moveTo(from.dx, from.dy)
        ..cubicTo(from.dx + 48, from.dy, to.dx + 48, to.dy, to.dx, to.dy);
    }
    final forward = b.left > a.left;
    final from = forward ? a.centerRight : a.centerLeft;
    final to = forward ? b.centerLeft : b.centerRight;
    final bend = (to.dx - from.dx) / 2;
    return Path()
      ..moveTo(from.dx, from.dy)
      ..cubicTo(from.dx + bend, from.dy, to.dx - bend, to.dy, to.dx, to.dy);
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (final link in graph.allLinks) {
      final a = rects[link.from], b = rects[link.to];
      if (a == null || b == null) continue;
      final on = lit.contains(link);
      final color = kConnLayerColors[graph.node(link.from)!.layer]!;
      final alpha = !focused ? 0.45 : (on ? 1.0 : 0.08);
      final path = _path(a, b);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = on ? 2.6 : 1.4
        ..color = color.withValues(alpha: alpha);
      if (graph.autoLinks.contains(link)) {
        _dashed(canvas, path, paint);
      } else {
        canvas.drawPath(path, paint);
      }
      _arrow(canvas, path, color.withValues(alpha: alpha));
      if (!on) continue;
      final p = _pointAt(path, t);
      if (p == null) continue;
      canvas.drawCircle(p, 7, Paint()..color = color.withValues(alpha: 0.3));
      canvas.drawCircle(p, 3.5, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_LinksPainter old) => true;
}

class _LinkDialog extends StatefulWidget {
  final InfraMapNode from, to;
  final List<String> journeys;
  final InfraLink? current;
  const _LinkDialog({required this.from, required this.to, required this.journeys, this.current});

  @override
  State<_LinkDialog> createState() => _LinkDialogState();
}

class _LinkDialogState extends State<_LinkDialog> {
  late final _label = TextEditingController(text: widget.current?.label);
  late final _journey = TextEditingController(text: widget.current?.journeys.join(', '));

  @override
  void dispose() {
    _label.dispose();
    _journey.dispose();
    super.dispose();
  }

  void _submit() => Navigator.pop(
        context,
        InfraLink(
          widget.from.id,
          widget.to.id,
          label: clipText(_label.text, kLinkLabelMax),
          journey: mergeJourneys(_journey.text.replaceAll(',', '|'), ''),
        ),
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('${widget.from.name} → ${widget.to.name}', style: alnText(15, weight: FontWeight.w800)),
        content: SizedBox(
          width: 460,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
              controller: _label,
              maxLength: kLinkLabelMax,
              decoration: const InputDecoration(labelText: 'O que passa de um para o outro (opcional)'),
            ),
            TextField(
              controller: _journey,
              maxLength: kLinkJourneyMax,
              decoration: const InputDecoration(labelText: 'Jornada (opcional)', hintText: 'Ex.: Lead chega'),
              onSubmitted: (_) => _submit(),
            ),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final j in widget.journeys)
                ActionChip(
                  label: Text(j),
                  onPressed: () => _journey.text = mergeJourneys(_journey.text.replaceAll(',', '|'), j).replaceAll('|', ', '),
                ),
            ]),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: _submit, child: const Text('Ligar')),
        ],
      );
}
