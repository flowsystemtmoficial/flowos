part of 'flowos_mindmap_editor_screen.dart';

extension _MindMapAnnotations on _FlowOSMindMapEditorScreenState {
  /// Paleta completa (base + extras) com botão de cor livre no final.
  Widget _annotationColorWrap(
    BuildContext ctx,
    Color selected,
    ValueChanged<Color> onPick,
  ) {
    final all = [..._kPalette, ..._kExtraColors];
    final isCustom = !all.any((c) => c.toARGB32() == selected.toARGB32());
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ...all.map((c) {
          final isSelected = c.toARGB32() == selected.toARGB32();
          return GestureDetector(
            onTap: () => onPick(c),
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: c,
                shape: BoxShape.circle,
                border: isSelected ? Border.all(color: Colors.white, width: 2) : Border.all(color: Colors.white12),
              ),
            ),
          );
        }),
        Tooltip(
          message: 'Cor personalizada',
          child: GestureDetector(
            onTap: () async {
              final c = await _pickCustomColor(ctx, selected);
              if (c != null) onPick(c);
            },
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const SweepGradient(colors: [
                  Color(0xFFEF4444),
                  Color(0xFFF59E0B),
                  Color(0xFF10B981),
                  Color(0xFF06B6D4),
                  Color(0xFF3B82F6),
                  Color(0xFF8B5CF6),
                  Color(0xFFEC4899),
                  Color(0xFFEF4444),
                ]),
                border: isCustom ? Border.all(color: Colors.white, width: 2) : null,
              ),
              child: Icon(
                isCustom ? Icons.check_rounded : Icons.colorize_rounded,
                size: 13,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Map<String, dynamic>> get _displayAnnotations {
    if (_tools['layout'] != 'sets' || _nodes.isEmpty) return _annotations;
    final root = _nodes.firstWhere(
      (n) => n['isRoot'] == true,
      orElse: () => _nodes.first,
    );
    return [
      ..._annotations,
      for (final edge in _edges.where((e) => e['from'] == root['id']))
        if (_nodeById(edge['to'] as String)
            case final Map<String, dynamic> node)
          {
            'type': 'boundary',
            'text': node['text'],
            'nodeIds': [node['id'], ..._descendantsOf(node['id'] as String)],
          },
    ];
  }

  List<Map<String, dynamic>> _exportLearningNodes() => [
    for (final node in _nodes)
      {
        ...node,
        'bullets': [
          if ('${node['description'] ?? ''}'.trim().isNotEmpty)
            '${node['description']}'.trim(),
          ...((node['bullets'] as List?) ?? []),
          if (node['mastered'] == true) 'Estudo: tópico dominado',
          if (node['isRoot'] == true) ..._creativeExportLines(),
          for (final a in _annotations)
            if (((a['nodeIds'] as List?) ?? []).contains(node['id']))
              '${a['type'] == 'summary' ? 'Resumo' : 'Grupo'}: ${a['text']}',
        ],
      },
  ];

  Rect? _annotationRect(
    Map<String, dynamic> annotation,
    List<Map<String, dynamic>> visible,
  ) {
    final ids = (annotation['nodeIds'] as List?) ?? [];
    Rect? bounds;
    for (final n in visible.where((n) => ids.contains(n['id']))) {
      final (above, below) = _nodeVerticalExtent(n);
      final x = _kCanvasCenter + (n['x'] as num).toDouble();
      final y = _kCanvasCenter + (n['y'] as num).toDouble();
      final rect = Rect.fromLTRB(
        x - _nodeWidth(n) / 2,
        y - above,
        x + _nodeWidth(n) / 2,
        y + below,
      );
      bounds = bounds == null ? rect : bounds.expandToInclude(rect);
    }
    if (bounds == null) return null;

    const padH = 36.0;
    const headerH = 46.0;
    const padTop = 16.0;
    const padBottom = 32.0;

    return Rect.fromLTRB(
      bounds.left - padH,
      bounds.top - headerH - padTop,
      math.max(bounds.right + padH, bounds.left + 260.0),
      bounds.bottom + padBottom,
    );
  }

  Iterable<Rect> _annotationRects(List<Map<String, dynamic>> visible) sync* {
    yield* _tableRects(visible);
    for (final annotation in _displayAnnotations) {
      final rect = _annotationRect(annotation, visible);
      if (rect != null) yield rect;
    }
  }

  List<Rect> _tableRects(List<Map<String, dynamic>> visible) {
    if (_tools['layout'] != 'table' || visible.isEmpty) return [];
    final width =
        _nodes.fold<double>(160, (v, n) => math.max(v, _nodeWidth(n))) + 80;
    final height =
        _nodes.fold<double>(56, (v, n) {
          final (above, below) = _nodeVerticalExtent(n);
          return math.max(v, above + below);
        }) +
        80;
    return [
      for (final node in visible)
        Rect.fromCenter(
          center: Offset(
            _kCanvasCenter + (node['x'] as num).toDouble(),
            _kCanvasCenter + (node['y'] as num).toDouble(),
          ),
          width: width,
          height: height,
        ),
    ];
  }

  List<Widget> _tableWidgets(List<Map<String, dynamic>> visible) => [
    for (final rect in _tableRects(visible))
      Positioned.fromRect(
        rect: rect,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              border: Border.all(color: Colors.white24),
            ),
          ),
        ),
      ),
  ];

  Future<void> _createThemeFrame({List<String>? targetNodeIds}) async {
    final ids = targetNodeIds ??
        (_groupSelection.isNotEmpty
            ? _groupSelection.toList()
            : (_selectedNodeId != null
                ? [_selectedNodeId!, ..._descendantsOf(_selectedNodeId!)]
                : <String>[]));

    if (ids.isEmpty) {
      _learningMessage(
        'Selecione os tópicos primeiro para criar um Quadro com Tema.',
      );
      return;
    }

    final ctrl = TextEditingController();
    Color selectedColor = const Color(0xFF8B5CF6);

    final quickThemes = [
      'Conversão Inteligente',
      'Pós-venda & Ativação',
      'Qualificação de Leads',
      'Nutrição de Leads',
      'Script de Fechamento',
      'Estrutura CRM',
    ];

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF151821),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: const [
              Icon(Icons.crop_square_rounded, color: Color(0xFF22D3EE), size: 22),
              SizedBox(width: 8),
              Text(
                'Novo Quadro com Tema',
                style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: ctrl,
                  autofocus: true,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  decoration: InputDecoration(
                    labelText: 'Nome do Tema / Seção',
                    suffixIcon: DictationButton(controller: ctrl),
                    hintText: 'Ex: Conversão Inteligente, Pós-venda',
                    labelStyle: TextStyle(color: Color(0xFF22D3EE)),
                    hintStyle: TextStyle(color: Colors.white30, fontSize: 13),
                    enabledBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: Colors.white24),
                    ),
                    focusedBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: Color(0xFF22D3EE), width: 2),
                    ),
                  ),
                  onSubmitted: (_) => Navigator.pop(ctx, true),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Sugestões de temas:',
                  style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: quickThemes.map((theme) {
                    final isCur = ctrl.text == theme;
                    return ActionChip(
                      backgroundColor: const Color(0xFF1F2430),
                      side: BorderSide(
                        color: isCur ? const Color(0xFF22D3EE) : Colors.white12,
                      ),
                      label: Text(
                        theme,
                        style: TextStyle(
                          color: isCur ? const Color(0xFF67E8F9) : Colors.white70,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: () {
                        ctrl.text = theme;
                        setDialogState(() {});
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Cor do quadro:',
                  style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                _annotationColorWrap(
                  ctx,
                  selectedColor,
                  (c) => setDialogState(() => selectedColor = c),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF8B5CF6)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Criar Quadro'),
            ),
          ],
        ),
      ),
    );

    await DictationSession.shared.release(ctrl);
    if (mounted && result == true && ctrl.text.trim().isNotEmpty) {
      final colorHex =
          '#${selectedColor.toARGB32().toRadixString(16).substring(2)}';
      _pushUndo();
      _change(
        () => _tools = {
          ..._tools,
          'annotations': [
            ..._annotations,
            {
              'id': _FlowOSMindMapEditorScreenState._uuid.v4(),
              'type': 'boundary',
              'text': ctrl.text.trim(),
              'color': colorHex,
              'nodeIds': ids,
            },
          ],
        },
      );
      _markDirty();
    }
  }

  Future<void> _editThemeFrame(Map<String, dynamic> annotation) async {
    final ctrl = TextEditingController(text: annotation['text']?.toString() ?? '');
    Color selectedColor = _colorFromHex(annotation['color']?.toString());

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF151821),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('Editar Quadro / Tema', style: TextStyle(color: Colors.white)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: ctrl,
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Tema',
                  suffixIcon: DictationButton(controller: ctrl),
                  labelStyle: TextStyle(color: Color(0xFF22D3EE)),
                ),
              ),
              const SizedBox(height: 14),
              const Text('Cor:', style: TextStyle(color: Colors.white54, fontSize: 12)),
              const SizedBox(height: 6),
              _annotationColorWrap(
                ctx,
                selectedColor,
                (c) => setDialogState(() => selectedColor = c),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                _deleteThemeFrame(annotation['id'] as String);
                Navigator.pop(ctx, false);
              },
              child: const Text('Excluir Quadro', style: TextStyle(color: Colors.redAccent)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );

    await DictationSession.shared.release(ctrl);
    if (mounted && result == true && ctrl.text.trim().isNotEmpty) {
      final colorHex = '#${selectedColor.toARGB32().toRadixString(16).substring(2)}';
      _pushUndo();
      _change(() {
        annotation['text'] = ctrl.text.trim();
        annotation['color'] = colorHex;
        _tools = {..._tools, 'annotations': _annotations};
      });
      _markDirty();
    }
  }

  void _deleteThemeFrame(String annotationId) {
    _pushUndo();
    _change(() {
      final updated = _annotations.where((a) => a['id'] != annotationId).toList();
      _tools = {..._tools, 'annotations': updated};
    });
    _markDirty();
  }

  List<Widget> _annotationWidgets(List<Map<String, dynamic>> visible) => [
    for (final annotation in _displayAnnotations)
      if (_annotationRect(annotation, visible) case final Rect rect)
        Positioned.fromRect(
          rect: rect,
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: (_colorFromHex(annotation['color']?.toString()))
                  .withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: (_colorFromHex(annotation['color']?.toString()))
                    .withValues(alpha: 0.4),
                width: 1.5,
              ),
              boxShadow: const [
                BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, 4)),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Faixa de cabeçalho com o Tema no topo
                Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF141720).withValues(alpha: 0.95),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
                    border: Border(
                      bottom: BorderSide(
                        color: (_colorFromHex(annotation['color']?.toString()))
                            .withValues(alpha: 0.25),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.crop_square_rounded,
                        size: 18,
                        color: _colorFromHex(annotation['color']?.toString()),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${annotation['type'] == 'summary' ? 'Resumo' : 'Grupo'}: ${annotation['text']}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.3,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 15, color: Colors.white70),
                        tooltip: 'Editar Tema / Cor',
                        constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                        padding: EdgeInsets.zero,
                        onPressed: () => _editThemeFrame(annotation),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 16, color: Colors.white54),
                        tooltip: 'Remover Quadro',
                        constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                        padding: EdgeInsets.zero,
                        onPressed: () => _deleteThemeFrame(annotation['id'] as String),
                      ),
                    ],
                  ),
                ),
                // Área interior vazia que não bloqueia cliques nos nós
                const Expanded(
                  child: IgnorePointer(
                    child: SizedBox.expand(),
                  ),
                ),
              ],
            ),
          ),
        ),
  ];
}
