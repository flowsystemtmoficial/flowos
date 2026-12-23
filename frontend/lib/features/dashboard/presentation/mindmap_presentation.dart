part of 'flowos_mindmap_editor_screen.dart';

/// Modo apresentação: percorre a árvore ramo a ramo, sem gravar nada no mapa.
extension _MindMapPresentation on _FlowOSMindMapEditorScreenState {
  Future<void> _startPresentation() async {
    _commitInline();
    await _save();
    if (!mounted || _nodes.isEmpty) return;
    final start =
        _selectedNodeId ??
        _nodes.firstWhere(
              (n) => n['isRoot'] == true,
              orElse: () => _nodes.first,
            )['id']
            as String;
    final children = <String, List<String>>{};
    for (final e in _edges) {
      (children[e['from'] as String] ??= []).add(e['to'] as String);
    }
    final order = <String>[];
    final seen = <String>{};
    void visit(String id) {
      if (_nodeById(id) == null || !seen.add(id)) return;
      order.add(id);
      for (final child in children[id] ?? const <String>[]) {
        visit(child);
      }
    }

    visit(start);
    _restore = (
      nodes: _deepCopyNodeList(_nodes),
      selected: _selectedNodeId,
      focus: _focusRootId,
      study: _studyNodeId,
      list: _listMode,
      camera: _transformCtrl.value.clone(),
    );
    _change(() {
      _slides = order;
      _listMode = false;
      _focusRootId = null;
      _studyNodeId = null;
      _groupSelection.clear();
    });
    _canvasFocus.requestFocus();
    _showSlide(0);
  }

  void _showSlide(int index) {
    final slides = _slides;
    if (slides == null || index < 0 || index >= slides.length) return;
    final current = slides[index];
    final open = <String>{current};
    var parent = _parentOf(current);
    while (parent != null && open.add(parent)) {
      parent = _parentOf(parent);
    }
    _change(() {
      _slide = index;
      _selectedNodeId = current;
      for (final n in _nodes) {
        n['collapsed'] = !open.contains(n['id']);
      }
      _relayoutTree();
    });
    // Espera o quadro: a barra superior some ao entrar e a área muda de tamanho.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _slides == null) return;
      final matrix = _matrixFor(
        _nodes.where((n) => _isInSlide(n['id'] as String)),
        maxScale: 1.4,
      );
      if (matrix != null) _animateCamera(matrix);
    });
  }

  /// O nó da vez e os filhos dele ficam em destaque.
  bool _isInSlide(String id) {
    final current = _slides?[_slide];
    return id == current || _parentOf(id) == current;
  }

  void _stopPresentation() {
    final restore = _restore;
    if (restore == null) return;
    _camera.stop();
    _motionFrom = {};
    _change(() {
      _slides = null;
      _restore = null;
      _nodes = restore.nodes;
      _selectedNodeId = restore.selected;
      _focusRootId = restore.focus;
      _studyNodeId = restore.study;
      _listMode = restore.list;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _transformCtrl.value = restore.camera;
    });
  }

  /// Cobre o canvas (nada é editável) e mostra os controles.
  Widget _presentationOverlay() {
    final total = _slides!.length;
    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _showSlide(_slide + 1),
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (velocity != 0) _showSlide(_slide + (velocity < 0 ? 1 : -1));
        },
        child: SafeArea(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              margin: const EdgeInsets.only(bottom: 20),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF1F2833),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Anterior',
                    color: Colors.white,
                    onPressed: _slide > 0
                        ? () => _showSlide(_slide - 1)
                        : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text(
                    '${_slide + 1} de $total',
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                  IconButton(
                    tooltip: 'Próximo',
                    color: Colors.white,
                    onPressed: _slide < total - 1
                        ? () => _showSlide(_slide + 1)
                        : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                  IconButton(
                    tooltip: 'Sair da apresentação (Esc)',
                    color: Colors.white70,
                    onPressed: _stopPresentation,
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
