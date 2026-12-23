part of 'flowos_mindmap_editor_screen.dart';

/// Criar e mexer rápido: texto direto no nó, teclado, colar lista e arrastar
/// para outro pai.
extension _MindMapQuickEdit on _FlowOSMindMapEditorScreenState {
  String? _parentOf(String id) {
    for (final e in _edges) {
      if (e['to'] == id) return e['from'] as String;
    }
    return null;
  }

  // ── Edição no próprio nó ───────────────────────────────────────────────────

  void _startInlineEdit(String id, {bool isNew = false}) {
    if (_inlineId == id) return;
    _commitInline();
    final node = _nodeById(id);
    if (node == null || node['fixed'] == true) return;
    _inlineCtrl.text = isNew ? '' : node['text']?.toString() ?? '';
    _inlineCtrl.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _inlineCtrl.text.length,
    );
    _change(() {
      _inlineId = id;
      _inlineIsNew = isNew;
      _selectedNodeId = id;
      _groupSelection.clear();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _inlineId != id) return;
      _inlineFocus.requestFocus();
      _ensureVisible(id);
    });
  }

  /// Fecha o campo. Nó novo sem texto (ou cancelado) é removido.
  void _commitInline({bool cancel = false}) {
    final id = _inlineId;
    if (id == null) return;
    final isNew = _inlineIsNew;
    final text = cancel ? '' : _inlineCtrl.text.trim();
    _inlineId = null;
    final node = _nodeById(id);
    if (node == null) {
      _change(() {});
      return;
    }
    if (isNew && text.isEmpty) {
      final parent = _parentOf(id);
      // Desfaz a criação sem deixar o nó vazio no histórico.
      if (_undoStack.isNotEmpty) _undoStack.removeLast();
      _change(() {
        _nodes.removeWhere((n) => n['id'] == id);
        _edges.removeWhere((e) => e['to'] == id || e['from'] == id);
        _selectedNodeId = parent;
        _relayoutTree();
      });
      _markDirty();
    } else if (text.isNotEmpty && text != node['text']) {
      // Para nó novo, o desfazer da criação já cobre o texto.
      if (!isNew) _pushUndo();
      _change(() {
        node['text'] = text;
        _relayoutTree();
      });
      _markDirty();
    } else {
      _change(() {});
    }
    _canvasFocus.requestFocus();
  }

  KeyEventResult _handleInlineKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final keys = HardwareKeyboard.instance;
    if (key == LogicalKeyboardKey.escape) {
      _commitInline(cancel: true);
    } else if ((key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter) &&
        !keys.isShiftPressed) {
      _commitInline();
    } else if (key == LogicalKeyboardKey.tab) {
      final id = _inlineId;
      _commitInline();
      if (id != null && _nodeById(id) != null) _addChildNode(id);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  Widget _buildInlineEditor(Map<String, dynamic> node) {
    final width = math.max(_nodeWidth(node), 200.0);
    final x = (node['x'] as num).toDouble();
    final y = (node['y'] as num).toDouble();
    return Positioned(
      key: ValueKey('inline-${node['id']}'),
      left: _kCanvasCenter + x - width / 2,
      top: _kCanvasCenter + y - _nodeBoxHeight(node) / 2,
      width: width,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: _handleInlineKey,
        child: Material(
          color: Colors.transparent,
          child: TextField(
            controller: _inlineCtrl,
            focusNode: _inlineFocus,
            minLines: 1,
            maxLines: null,
            keyboardType: TextInputType.text,
            textInputAction: TextInputAction.done,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            onSubmitted: (_) => _commitInline(),
            onTapOutside: (_) => _commitInline(),
            decoration: InputDecoration(
              hintText: 'Nova ideia',
              hintStyle: const TextStyle(color: Colors.white38),
              filled: true,
              fillColor: const Color(0xFF151B26),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 18,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFF8B5CF6), width: 2),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFF8B5CF6), width: 2),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── Teclado ────────────────────────────────────────────────────────────────

  /// Atalhos do canvas. Só valem com o foco no próprio canvas, então ficam
  /// desligados enquanto há um campo de texto aberto.
  KeyEventResult _handleCanvasKey(FocusNode focus, KeyEvent event) {
    if (event is KeyUpEvent || !focus.hasPrimaryFocus) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final keys = HardwareKeyboard.instance;
    final command = keys.isControlPressed || keys.isMetaPressed;
    if (_slides != null) {
      if (key == LogicalKeyboardKey.escape) {
        _stopPresentation();
      } else if (key == LogicalKeyboardKey.arrowRight ||
          key == LogicalKeyboardKey.arrowDown ||
          key == LogicalKeyboardKey.space ||
          key == LogicalKeyboardKey.enter ||
          key == LogicalKeyboardKey.pageDown) {
        _showSlide(_slide + 1);
      } else if (key == LogicalKeyboardKey.arrowLeft ||
          key == LogicalKeyboardKey.arrowUp ||
          key == LogicalKeyboardKey.pageUp) {
        _showSlide(_slide - 1);
      } else {
        return KeyEventResult.ignored;
      }
      return KeyEventResult.handled;
    }
    if (_isLoading || _errorMsg != null) return KeyEventResult.ignored;
    final selected = _selectedNodeId;
    if (command) {
      if (key == LogicalKeyboardKey.keyZ) {
        keys.isShiftPressed ? _redo() : _undo();
      } else if (key == LogicalKeyboardKey.keyY) {
        _redo();
      } else if (key == LogicalKeyboardKey.keyV && selected != null) {
        unawaited(_pasteOutline(selected));
      } else if (key == LogicalKeyboardKey.enter && selected != null) {
        _editNodeText(selected);
      } else {
        return KeyEventResult.ignored;
      }
    } else if (key == LogicalKeyboardKey.tab) {
      _addChildNode(selected);
    } else if (key == LogicalKeyboardKey.enter && selected != null) {
      _addSiblingNode(selected);
    } else if (key == LogicalKeyboardKey.f2 && selected != null) {
      _listMode ? _quickEdit(selected) : _startInlineEdit(selected);
    } else if (key == LogicalKeyboardKey.space && selected != null) {
      if (_edges.any((e) => e['from'] == selected)) _toggleCollapse(selected);
    } else if (key == LogicalKeyboardKey.delete ||
        key == LogicalKeyboardKey.backspace) {
      _deleteSelectedNodes();
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      _navigate(-1, 0);
    } else if (key == LogicalKeyboardKey.arrowRight) {
      _navigate(1, 0);
    } else if (key == LogicalKeyboardKey.arrowUp) {
      _navigate(0, -1);
    } else if (key == LogicalKeyboardKey.arrowDown) {
      _navigate(0, 1);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _addSiblingNode(String id) {
    final parent = _parentOf(id);
    if (parent == null) {
      _addChildNode(id);
    } else {
      _addChildNode(parent, after: id);
    }
  }

  /// Setas: esquerda/direita vão para pai ou filho daquele lado; cima/baixo,
  /// para o nó mais próximo, com preferência pelos irmãos.
  void _navigate(int dx, int dy) {
    final visible = _nodes.where((n) => _lastVisible.contains(n['id'])).toList();
    if (visible.isEmpty) return;
    final selected = _selectedNodeId == null ? null : _nodeById(_selectedNodeId!);
    if (selected == null) {
      _selectAndShow(visible.first['id'] as String);
      return;
    }
    double px(Map n) => (n['x'] as num).toDouble();
    double py(Map n) => (n['y'] as num).toDouble();
    final id = selected['id'] as String;
    final parent = _parentOf(id);
    Map<String, dynamic>? best;
    var bestScore = double.infinity;
    for (final n in visible) {
      final other = n['id'] as String;
      if (other == id) continue;
      final ox = px(n) - px(selected);
      final oy = py(n) - py(selected);
      double score;
      if (dx != 0) {
        final related = other == parent || _parentOf(other) == id;
        if (!related || ox * dx <= 0) continue;
        score = oy.abs();
      } else {
        if (oy * dy <= 0) continue;
        final sibling = _parentOf(other) == parent;
        score = oy.abs() + ox.abs() * 3 + (sibling ? 0 : 10000);
      }
      if (score < bestScore) {
        bestScore = score;
        best = n;
      }
    }
    if (best != null) _selectAndShow(best['id'] as String);
  }

  void _selectAndShow(String id) {
    _change(() {
      _selectedNodeId = id;
      _groupSelection.clear();
    });
    _ensureVisible(id);
  }

  // ── Colar lista ────────────────────────────────────────────────────────────

  Future<void> _pasteOutline(String parentId) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    _insertOutline(parentId, data?.text ?? '');
  }

  /// Cria os tópicos da lista abaixo de [parentId], respeitando o recuo.
  void _insertOutline(String parentId, String text) {
    final items = parseMindMapOutline(text).take(500).toList();
    final parent = _nodeById(parentId);
    if (items.isEmpty || parent == null) return;
    _pushUndo();
    _change(() {
      parent['collapsed'] = false;
      final stack = <(int, String)>[];
      for (final item in items) {
        while (stack.isNotEmpty && stack.last.$1 >= item.depth) {
          stack.removeLast();
        }
        final id = _FlowOSMindMapEditorScreenState._uuid.v4();
        _nodes.add({
          'id': id,
          'text': item.text,
          'x': (parent['x'] as num).toDouble(),
          'y': (parent['y'] as num).toDouble(),
          'color': '#8B5CF6',
        });
        _edges.add({'from': stack.isEmpty ? parentId : stack.last.$2, 'to': id});
        stack.add((item.depth, id));
      }
      _relayoutTree();
    });
    _markDirty();
  }

  // ── Arrastar para outro pai ────────────────────────────────────────────────

  /// Nó sob o cursor que pode receber [dragged] como filho.
  String? _dropTargetAt(String dragged, Offset globalPosition) {
    if (_groupSelection.length > 1 ||
        _nodeById(dragged)?['isRoot'] == true ||
        _nodeById(dragged)?['fixed'] == true) {
      return null;
    }
    final box = _viewerKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return null;
    final point = _transformCtrl.toScene(box.globalToLocal(globalPosition));
    final excluded = {dragged, ..._descendantsOf(dragged), ?_parentOf(dragged)};
    for (final n in _nodes) {
      final id = n['id'] as String;
      if (excluded.contains(id) || !_lastVisible.contains(id)) continue;
      if (_canvasRect(n).contains(point)) return id;
    }
    return null;
  }

  Rect _canvasRect(Map<String, dynamic> node) => Rect.fromCenter(
    center: Offset(
      _kCanvasCenter + (node['x'] as num).toDouble(),
      _kCanvasCenter + (node['y'] as num).toDouble(),
    ),
    width: _nodeWidth(node),
    height: _nodeBoxHeight(node),
  );

  /// Ao soltar sobre outro nó, o ramo passa a ser filho dele. O desfazer já foi
  /// guardado no começo do arrasto.
  void _finishDrag(String id) {
    final target = _dropTargetId;
    if (target == null) return;
    _change(() {
      _dropTargetId = null;
      final index = _edges.indexWhere((e) => e['to'] == id);
      if (index < 0) {
        _edges.add({'from': target, 'to': id});
      } else {
        final edge = _edges.removeAt(index);
        _edges.add({...edge, 'from': target});
      }
      _nodeById(target)?['collapsed'] = false;
      _relayoutTree();
    });
    _markDirty();
  }
}
