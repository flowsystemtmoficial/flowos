part of 'flowos_mindmap_editor_screen.dart';

extension _MindMapCreativeTools on _FlowOSMindMapEditorScreenState {
  Future<void> _openCreativeJourney() async {
    // Flush an outstanding map save before opening a second editing surface.
    while (_saving) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (!mounted) return;
    }
    _autosaveTimer?.cancel();
    if (_dirty) await _save();
    if (!mounted) return;
    if (_dirty) {
      _learningMessage('Salve o mapa antes de abrir a jornada.');
      return;
    }
    final raw = _tools['creative'];
    final data = raw is Map
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{};
    data.putIfAbsent(
      'goalNodeId',
      () => _FlowOSMindMapEditorScreenState._uuid.v4(),
    );
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CreativeJourneyScreen(
          initialData: data,
          nodes: _deepCopyNodeList(_nodes),
          onSave: _persistCreativeJourney,
          client: widget.api.prefixo == MindMapApi.triforce.prefixo
              ? ref.read(convexClientProvider)
              : null,
        ),
      ),
    );
  }

  Future<void> _persistCreativeJourney(Map<String, dynamic> data) async {
    if (!mounted) throw StateError('O mapa foi fechado.');
    _autosaveTimer?.cancel();
    _pushUndo();
    _change(() {
      _tools = {..._tools, 'creative': CreativeJourney(data).data};
      final journey = CreativeJourney(data);
      final root = _nodes.firstWhere(
        (n) => n['isRoot'] == true,
        orElse: () => _nodes.first,
      );
      final goalId = data['goalNodeId'] as String;
      if (journey.goal.trim().isNotEmpty) {
        final goal = _nodeById(goalId);
        if (goal == null) {
          _nodes.add({
            'id': goalId,
            'text': journey.goal,
            'x': 0.0,
            'y': 0.0,
            'color': '#F5C542',
          });
          _edges.add({'from': root['id'], 'to': goalId});
        } else {
          goal['text'] = journey.goal;
        }
        for (final idea in journey.ideas) {
          final id = idea['nodeId'] as String;
          final node = _nodeById(id);
          if (node == null) {
            _nodes.add({
              'id': id,
              'text': idea['title'],
              'x': 0.0,
              'y': 0.0,
              'color': '#8B5CF6',
            });
            _edges.add({'from': goalId, 'to': id});
          } else {
            node['text'] = idea['title'];
          }
        }
      }
      _relayoutTree();
    });
    _markDirty();
    await _save();
    if (_dirty) throw StateError(_saveWarning ?? 'Alterações ainda não salvas.');
  }

  List<String> _creativeExportLines() {
    final raw = _tools['creative'];
    if (raw is! Map) return [];
    final journey = CreativeJourney(Map<String, dynamic>.from(raw));
    return [
      ...journey.exportLines(),
      for (final round in ((journey.data['rounds'] as List?) ?? [])) ...[
        'Rodada anterior:',
        ...CreativeJourney(
          Map<String, dynamic>.from(round as Map),
        ).exportLines(),
      ],
    ];
  }
}
