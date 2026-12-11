part of 'flowos_mindmap_editor_screen.dart';

extension _MindMapLearningTools on _FlowOSMindMapEditorScreenState {
  List<Map<String, dynamic>> get _annotations =>
      ((_tools['annotations'] as List?) ?? [])
          .map((value) => Map<String, dynamic>.from(value as Map))
          .toList();

  Widget _learningMenu() => PopupMenuButton<String>(
    tooltip: 'Estruturas e estudo',
    icon: const Icon(Icons.psychology_outlined),
    enabled: !_isLoading && _errorMsg == null,
    onSelected: _runLearningAction,
    itemBuilder: (_) => [
      const PopupMenuItem(
        value: 'creative',
        child: Text('Ideação → Aplicação'),
      ),
      const PopupMenuDivider(),
      PopupMenuItem(
        value: 'undo',
        enabled: _undoStack.isNotEmpty,
        child: const Text('Desfazer'),
      ),
      const PopupMenuItem(value: 'background', child: Text('Fundo do mapa')),
      const PopupMenuDivider(),
      for (final entry in mindMapLayouts.entries)
        PopupMenuItem(value: entry.key, child: Text('Layout: ${entry.value}')),
      const PopupMenuDivider(),
      const PopupMenuItem(value: 'relation', child: Text('Relacionar ideias')),
      const PopupMenuItem(
        value: 'summary',
        child: Text('Criar resumo de tópicos'),
      ),
      const PopupMenuItem(
        value: 'boundary',
        child: Text('Criar limite de tópicos'),
      ),
      const PopupMenuItem(
        value: 'annotations',
        child: Text('Editar resumos e limites'),
      ),
      const PopupMenuDivider(),
      const PopupMenuItem(
        value: 'decompose',
        child: Text('Construir mapa de decomposição'),
      ),
      const PopupMenuItem(
        value: 'study',
        child: Text('Estudar um tópico por vez'),
      ),
    ],
  );

  Future<String?> _askLearningText(
    String title, {
    String initial = '',
    String? hint,
  }) async {
    final controller = TextEditingController(text: initial);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xED1F2833),
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 1,
          maxLines: 6,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                Navigator.pop(ctx, controller.text.trim());
              }
            },
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
    // The route can still reference the controller during its closing animation.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    controller.dispose();
    return result;
  }

  Future<void> _runLearningAction(String action) async {
    if (mindMapLayouts.containsKey(action)) {
      _pushUndo();
      _change(() {
        _tools = {..._tools, 'layout': action};
        _relayoutTree();
      });
      _markDirty();
      return;
    }
    switch (action) {
      case 'strategic_guide':
        _openStrategicGuideModal();
      case 'add_keyword':
        _insertStrategicNode('keyword');
      case 'add_focus_question':
        _insertStrategicNode('focus_question');
      case 'add_ted':
        _insertStrategicNode('ted');
      case 'creative':
        await _openCreativeJourney();
      case 'undo':
        _undo();
      case 'background':
        await _editBackground();
      case 'relation':
        final source = _selectedNodeId;
        if (source == null) {
          _learningMessage('Selecione a ideia de origem primeiro.');
          return;
        }
        final node = _nodeById(source)!;
        final target = await _pickNodeToLink(
          context,
          source,
          _nodeLinkIds(node),
        );
        if (!mounted || target == null) return;
        _pushUndo();
        _change(() => node['links'] = [..._nodeLinkIds(node), target]);
        _markDirty();
      case 'summary':
      case 'boundary':
        await _createAnnotation(action);
      case 'annotations':
        await _manageAnnotations();
      case 'decompose':
        await _buildDecomposition();
      case 'study':
        _studyRootId = _selectedNodeId;
        _showStudyTopics();
    }
  }

  void _learningMessage(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _createAnnotation(String type) async {
    final ids = _groupSelection.isNotEmpty
        ? _groupSelection.toList()
        : [?_selectedNodeId];
    if (ids.isEmpty) {
      _learningMessage(
        'Selecione os tópicos: pressione e segure uma ideia, depois toque nas outras.',
      );
      return;
    }
    final text = await _askLearningText(
      type == 'summary' ? 'Resumo dos tópicos selecionados' : 'Nome do grupo',
    );
    if (!mounted || text == null) return;
    _pushUndo();
    _change(
      () => _tools = {
        ..._tools,
        'annotations': [
          ..._annotations,
          {
            'id': _FlowOSMindMapEditorScreenState._uuid.v4(),
            'type': type,
            'text': text,
            'nodeIds': ids,
          },
        ],
      },
    );
    _markDirty();
  }

  Future<void> _manageAnnotations() async {
    final selected = await _pickFromList<String>(
      dialogContext: context,
      title: 'Resumos e limites',
      emptyText: 'Selecione tópicos e crie um resumo ou limite.',
      options: [
        for (final a in _annotations)
          (
            value: a['id'] as String,
            label: a['text'].toString(),
            subtitle: a['type'] == 'summary' ? 'Resumo' : 'Limite',
          ),
      ],
    );
    if (!mounted || selected == null) return;
    final annotation = _annotations.firstWhere((a) => a['id'] == selected);
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(annotation['text'].toString()),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'edit'),
            child: const Text('Editar texto'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'delete'),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (!mounted || action == null) return;
    final text = action == 'edit'
        ? await _askLearningText(
            'Editar texto',
            initial: annotation['text'].toString(),
          )
        : null;
    if (!mounted || (action == 'edit' && text == null)) return;
    _pushUndo();
    _change(
      () => _tools = {
        ..._tools,
        'annotations': [
          for (final a in _annotations)
            if (a['id'] != selected)
              a
            else if (action == 'edit')
              {...a, 'text': text},
        ],
      },
    );
    _markDirty();
  }
}
