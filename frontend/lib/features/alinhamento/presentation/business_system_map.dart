import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data/business.dart';
import 'alinhamento_theme.dart';
import 'business_map_layout.dart';
import 'business_map_node.dart';
import 'business_map_painter.dart';

class BizSystemMap extends StatefulWidget {
  final List<Map<String, dynamic>> stages;
  final List<BizAgent> agents;
  final ValueChanged<int>? onEdit;
  final void Function(int index, Offset position)? onMove;
  final bool expanded;
  final bool autoSave;
  const BizSystemMap({
    super.key,
    required this.stages,
    this.agents = const [],
    this.onEdit,
    this.onMove,
    this.expanded = false,
    this.autoSave = false,
  });
  @override
  State<BizSystemMap> createState() => _BizSystemMapState();
}

class _BizSystemMapState extends State<BizSystemMap> {
  final _transform = TransformationController();
  String? _selected;
  Size _viewport = Size.zero;
  late BizMapLayout _layout;
  bool _fitPending = true;
  Offset? _dragStart, _nodeStart;

  @override
  void initState() {
    super.initState();
    _layout = BizMapLayout.fromStages(widget.stages);
  }

  @override
  void didUpdateWidget(covariant BizSystemMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stages != widget.stages) {
      _layout = BizMapLayout.fromStages(widget.stages);
      _fitPending = oldWidget.stages.length != widget.stages.length;
      if (!widget.stages.any((s) => s['id'] == _selected)) _selected = null;
    }
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _fit() {
    if (_viewport.isEmpty) return;
    final scale = math
        .min(
          (_viewport.width - 32) / _layout.size.width,
          (_viewport.height - 32) / _layout.size.height,
        )
        .clamp(.05, 1.0);
    _transform.value = Matrix4.identity()
      ..setTranslationRaw(
        (_viewport.width - _layout.size.width * scale) / 2,
        (_viewport.height - _layout.size.height * scale) / 2,
        0,
      )
      ..scaleByDouble(scale, scale, 1, 1);
  }

  void _zoom(double factor) {
    final oldScale = _transform.value.storage[0];
    final scale = (oldScale * factor).clamp(.05, 2.0);
    final center = Offset(_viewport.width / 2, _viewport.height / 2);
    final scene = _transform.toScene(center);
    _transform.value = Matrix4.identity()
      ..setTranslationRaw(
        center.dx - scene.dx * scale,
        center.dy - scene.dy * scale,
        0,
      )
      ..scaleByDouble(scale, scale, 1, 1);
  }

  void _move(int index, DragUpdateDetails details) {
    if (_dragStart == null || _nodeStart == null) return;
    final id = widget.stages[index]['id'].toString();
    final point =
        _nodeStart! +
        (details.globalPosition - _dragStart!) / _transform.value.storage[0];
    final bounded = Offset(
      point.dx.clamp(-10000, 10000),
      point.dy.clamp(-10000, 10000),
    );
    setState(() {
      _selected = id;
      final next = BizMapLayout.fromPositions({
        for (final key in _layout.positions.keys)
          key: key == id ? bounded : _layout.worldPosition(key),
      });
      final shift =
          (next.origin - _layout.origin) * _transform.value.storage[0];
      final matrix = _transform.value.clone();
      matrix.setTranslationRaw(
        matrix.storage[12] - shift.dx,
        matrix.storage[13] - shift.dy,
        0,
      );
      _transform.value = matrix;
      _layout = next;
    });
  }

  String? _agentName(Object? id) {
    for (final agent in widget.agents) {
      if (agent.id == id) return agent.name;
    }
    return null;
  }

  void _inspect(int index) {
    setState(() => _selected = widget.stages[index]['id'].toString());
    final stage = widget.stages[index];
    final color = bizMapColors[bizStageLane(stage['id'].toString())];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF141A27),
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .72,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    stage['name'].toString(),
                    style: alnText(22, weight: FontWeight.w800, color: color),
                  ),
                  const SizedBox(height: 12),
                  if (stage['target'] != null)
                    Text(
                      'Meta mínima: ${stage['target']}%\n${stage['basis']}',
                      style: alnText(14, color: color),
                    ),
                  const SizedBox(height: 16),
                  Text(stage['instructions'].toString(), style: alnText(14)),
                  const SizedBox(height: 16),
                  Text(
                    _agentName(stage['agent_id']) ??
                        'Agente de IA ainda não selecionado',
                    style: alnText(13, color: kAlnTextSec),
                  ),
                  if ((stage['material'] ?? '').toString().isNotEmpty) ...[
                    const SizedBox(height: 16),
                    SelectableText(
                      'Scripts e materiais\n${stage['material']}',
                      style: alnText(13),
                    ),
                  ],
                  const SizedBox(height: 16),
                  for (final edge in stage['transitions'] as List? ?? [])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        '→ ${edge['condition']}\n${widget.stages.firstWhere((s) => s['id'] == edge['to'], orElse: () => {'name': edge['to']})['name']}',
                        style: alnText(13, color: color),
                      ),
                    ),
                  if (widget.onEdit != null)
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        widget.onEdit!(index);
                      },
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Editar etapa'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: 16,
        runSpacing: 8,
        children: [
          for (final (index, label) in [
            (0, 'Entrada e qualificação'),
            (1, 'Quentes'),
            (2, 'Mornos'),
            (3, 'Frios'),
            (4, 'Venda'),
          ])
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: bizMapColors[index],
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(label, style: alnText(11, color: kAlnTextSec)),
              ],
            ),
        ],
      ),
      const SizedBox(height: 12),
      SizedBox(
        height: widget.expanded
            ? math.max(250, MediaQuery.sizeOf(context).height - 220)
            : 470,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: ColoredBox(
            color: const Color(0xFF0C1220),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final viewport = Size(
                  constraints.maxWidth,
                  constraints.maxHeight,
                );
                if (_viewport != viewport || _fitPending) {
                  _viewport = viewport;
                  _fitPending = false;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) _fit();
                  });
                }
                return Stack(
                  children: [
                    InteractiveViewer(
                      transformationController: _transform,
                      constrained: false,
                      minScale: .05,
                      maxScale: 2,
                      boundaryMargin: const EdgeInsets.all(600),
                      child: SizedBox(
                        width: _layout.size.width,
                        height: _layout.size.height,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: CustomPaint(
                                painter: BizMapPainter(
                                  layout: _layout,
                                  stages: widget.stages,
                                  selected: _selected,
                                ),
                              ),
                            ),
                            for (var i = 0; i < widget.stages.length; i++)
                              Positioned(
                                left: _layout
                                    .positions[widget.stages[i]['id']]!
                                    .dx,
                                top: _layout
                                    .positions[widget.stages[i]['id']]!
                                    .dy,
                                width: bizNodeSize.width,
                                height: bizNodeSize.height,
                                child: GestureDetector(
                                  onPanStart: widget.onMove == null
                                      ? null
                                      : (details) {
                                          _dragStart = details.globalPosition;
                                          _nodeStart = _layout.worldPosition(
                                            widget.stages[i]['id'].toString(),
                                          );
                                        },
                                  onPanUpdate: widget.onMove == null
                                      ? null
                                      : (details) => _move(i, details),
                                  onPanEnd: widget.onMove == null
                                      ? null
                                      : (_) {
                                          widget.onMove!(
                                            i,
                                            _layout.worldPosition(
                                              widget.stages[i]['id'].toString(),
                                            ),
                                          );
                                          _dragStart = null;
                                          _nodeStart = null;
                                        },
                                  onPanCancel: () {
                                    _dragStart = null;
                                    _nodeStart = null;
                                  },
                                  child: BizMapNode(
                                    stage: widget.stages[i],
                                    selected:
                                        _selected == widget.stages[i]['id'],
                                    agentName: _agentName(
                                      widget.stages[i]['agent_id'],
                                    ),
                                    onTap: () => _inspect(i),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      right: 12,
                      top: 12,
                      child: Material(
                        color: const Color(0xEE1B2434),
                        borderRadius: BorderRadius.circular(12),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Diminuir zoom',
                              onPressed: () => _zoom(.8),
                              icon: const Icon(Icons.remove, size: 19),
                            ),
                            IconButton(
                              tooltip: 'Aumentar zoom',
                              onPressed: () => _zoom(1.25),
                              icon: const Icon(Icons.add, size: 19),
                            ),
                            IconButton(
                              tooltip: 'Enquadrar mapa',
                              onPressed: () {
                                setState(() => _selected = null);
                                _fit();
                              },
                              icon: const Icon(Icons.fit_screen, size: 19),
                            ),
                            if (!widget.expanded)
                              IconButton(
                                tooltip: 'Tela cheia',
                                onPressed: () => showDialog(
                                  context: context,
                                  useSafeArea: true,
                                  builder: (context) => Dialog.fullscreen(
                                    backgroundColor: kAlnBackground,
                                    child: SafeArea(
                                      child: Padding(
                                        padding: const EdgeInsets.all(20),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    'Mapa do sistema',
                                                    style: alnText(
                                                      20,
                                                      weight: FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                                IconButton(
                                                  tooltip: 'Fechar mapa',
                                                  onPressed: () =>
                                                      Navigator.pop(context),
                                                  icon: const Icon(Icons.close),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 16),
                                            Expanded(
                                              child: SingleChildScrollView(
                                                child: BizSystemMap(
                                                  stages: widget.stages,
                                                  agents: widget.agents,
                                                  onMove: widget.onMove,
                                                  autoSave: widget.autoSave,
                                                  onEdit: widget.onEdit == null
                                                      ? null
                                                      : (index) {
                                                          Navigator.pop(
                                                            context,
                                                          );
                                                          widget.onEdit!(index);
                                                        },
                                                  expanded: true,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                icon: const Icon(Icons.fullscreen, size: 19),
                              ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 14,
                      bottom: 12,
                      child: IgnorePointer(
                        child: Text(
                          widget.onMove == null
                              ? 'Arraste para explorar · selecione uma etapa\nLinhas tracejadas indicam retornos'
                              : widget.autoSave
                              ? 'Arraste os blocos para mover · fundo para explorar\nAs posições são salvas automaticamente'
                              : 'Arraste os blocos para mover · fundo para explorar\nSalve o sistema para manter as posições',
                          style: alnText(11, color: kAlnTextSec),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ],
  );
}
