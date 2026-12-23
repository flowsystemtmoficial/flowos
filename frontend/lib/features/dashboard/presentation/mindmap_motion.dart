part of 'flowos_mindmap_editor_screen.dart';

/// Acima disso o mapa muda sem animar, para não engasgar.
const _kMaxAnimatedNodes = 300;

/// Rearranjo animado e câmera. As posições gravadas são sempre as finais; a
/// animação só desloca o que é desenhado.
extension _MindMapMotion on _FlowOSMindMapEditorScreenState {
  void _relayoutTree() {
    final before = <String, Offset>{
      for (final n in _nodes)
        n['id'] as String: _positionOf(_shownNode(n)),
    };
    _computeLayout();
    _motionFrom = {};
    if (_lastVisible.isEmpty || _lastVisible.length > _kMaxAnimatedNodes) return;
    final parentOf = {
      for (final e in _edges) e['to'] as String: e['from'] as String,
    };
    for (final n in _nodes) {
      final id = n['id'] as String;
      // Nó novo ou recém-aberto nasce a partir do pai.
      final start = _lastVisible.contains(id) ? before[id] : before[parentOf[id]];
      if (start == null) continue;
      final delta = start - _positionOf(n);
      if (delta != Offset.zero) _motionFrom[id] = delta;
    }
    if (_motionFrom.isNotEmpty) _motion.forward(from: 0);
  }

  Offset _positionOf(Map<String, dynamic> node) => Offset(
    (node['x'] as num).toDouble(),
    (node['y'] as num).toDouble(),
  );

  /// Cópia do nó na posição do quadro atual da animação.
  Map<String, dynamic> _shownNode(Map<String, dynamic> node) {
    final delta = _motionFrom[node['id']];
    if (delta == null || _motion.isCompleted) return node;
    final position =
        _positionOf(node) +
        delta * (1 - Curves.easeOutCubic.transform(_motion.value));
    return {...node, 'x': position.dx, 'y': position.dy};
  }

  Size get _viewportSize {
    final box = _viewerKey.currentContext?.findRenderObject() as RenderBox?;
    return box?.size ?? MediaQuery.of(context).size;
  }

  Matrix4 _cameraMatrix(double tx, double ty, double scale) =>
      Matrix4.identity()
        ..translateByDouble(tx, ty, 0, 1)
        ..scaleByDouble(scale, scale, scale, 1);

  /// Enquadramento que mostra todos os [nodes].
  Matrix4? _matrixFor(
    Iterable<Map<String, dynamic>> nodes, {
    double maxScale = _kMaxScale,
  }) {
    Rect? bounds;
    for (final n in nodes) {
      final (above, below) = _nodeVerticalExtent(n);
      final center = _positionOf(n);
      final rect = Rect.fromLTRB(
        center.dx - _nodeWidth(n) / 2,
        center.dy - above,
        center.dx + _nodeWidth(n) / 2,
        center.dy + below,
      );
      bounds = bounds?.expandToInclude(rect) ?? rect;
    }
    if (bounds == null) return null;
    final size = _viewportSize;
    const padding = 80.0;
    var scale = math.min(
      (size.width - padding * 2) / math.max(bounds.width, 1.0),
      (size.height - padding * 2) / math.max(bounds.height, 1.0),
    );
    if (!scale.isFinite || scale <= 0) scale = 1.0;
    scale = scale.clamp(_kMinScale, maxScale);
    return _cameraMatrix(
      size.width / 2 - scale * (_kCanvasCenter + bounds.center.dx),
      size.height / 2 - scale * (_kCanvasCenter + bounds.center.dy),
      scale,
    );
  }

  void _animateCamera(Matrix4 target) {
    _camera.stop();
    _cameraTween = Matrix4Tween(begin: _transformCtrl.value, end: target)
        .animate(CurvedAnimation(parent: _camera, curve: Curves.easeInOutCubic));
    _camera.forward(from: 0);
  }

  /// Desliza a tela só se o nó estiver fora da área visível.
  void _ensureVisible(String id) {
    final node = _nodeById(id);
    if (node == null || _listMode) return;
    final matrix = _transformCtrl.value;
    final rect = MatrixUtils.transformRect(matrix, _canvasRect(node));
    final area = (Offset.zero & _viewportSize).deflate(48);
    double shift(double start, double end, double min, double max) =>
        start < min ? min - start : (end > max ? max - end : 0);
    final dx = shift(rect.left, rect.right, area.left, area.right);
    final dy = shift(rect.top, rect.bottom, area.top, area.bottom);
    if (dx == 0 && dy == 0) return;
    final translation = matrix.getTranslation();
    _animateCamera(
      _cameraMatrix(
        translation.x + dx,
        translation.y + dy,
        matrix.getMaxScaleOnAxis(),
      ),
    );
  }
}
