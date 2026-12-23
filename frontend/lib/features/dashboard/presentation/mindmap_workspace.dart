part of 'flowos_mindmap_editor_screen.dart';

extension _MindMapWorkspace on _FlowOSMindMapEditorScreenState {
  Future<String?> _pickMapOption({required String title, required List<String> items,
    required String Function(String) labelOf}) => _pickFromList<String>(
      dialogContext: context, title: title,
      options: [for (final id in items) (value: id, label: labelOf(id), subtitle: null)]);
  _MindMapSnapshot _snapshot() => _MindMapSnapshot(nodes: _deepCopyNodeList(_nodes),
    edges: _deepCopyNodeList(_edges), background: _background == null ? null : Map.from(_background!),
    tools: jsonDecode(jsonEncode(_tools)) as Map<String, dynamic>);

  void _redo() {
    if (_redoStack.isEmpty) return;
    _undoStack.add(_snapshot());
    final value = _redoStack.removeLast();
    _change(() {
      _nodes = value.nodes; _edges = value.edges; _tools = value.tools;
      _background = value.background; _selectedNodeId = null; _groupSelection.clear();
    });
    _markDirty();
  }

  PreferredSizeWidget _workspaceBar() => PreferredSize(
    preferredSize: const Size.fromHeight(48),
    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Row(children: [
      IconButton(tooltip: _listMode ? 'Ver mapa' : 'Ver lista',
        onPressed: () => _change(() => _listMode = !_listMode),
        icon: Icon(_listMode ? Icons.account_tree : Icons.format_list_bulleted)),
      Expanded(child: InkWell(onTap: _saveWarning == null ? null : _save,
        child: Text(_saveWarning ?? (_saving ? 'Salvando…' : _dirty ? 'Alterações pendentes' : 'Salvo'),
          maxLines: 1, overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: _saveWarning == null ? Colors.white60 : Colors.orange)))),
      if (_focusRootId != null) TextButton(onPressed: () => _change(() => _focusRootId = null), child: const Text('Ver tudo')),
      IconButton(tooltip: 'Buscar tópico', onPressed: _searchNodes, icon: const Icon(Icons.search)),
    ])),
  );

  Widget _workspaceMenu() => PopupMenuButton<String>(
    tooltip: 'Organizar e desenvolver', icon: const Icon(Icons.tune),
    enabled: !_isLoading && _errorMsg == null,
    onSelected: (value) async {
      switch (value) {
        case 'redo': _redo(); break;
        case 'present': await _startPresentation(); break;
        case 'duplicate': await _duplicateBranch(); break;
        case 'move': await _moveBranch(); break;
        case 'focus': _change(() => _focusRootId = _selectedNodeId); break;
        case 'batch': await _addBatch(); break;
        case 'versions': await _showVersions(); break;
        case 'business': await _linkBusiness(); break;
        case 'action': await _createBusinessAction(); break;
        case 'mentor': await _askMapMentor(); break;
        case 'reload':
          await _storeDraft();
          _draftChecked = false;
          _autosaveTimer?.cancel();
          if (_saveFuture != null) await _saveFuture;
          if (!mounted) return;
          await _fetchMap();
          break;
      }
    },
    itemBuilder: (_) => [
      const PopupMenuItem(value: 'present', child: Text('Apresentar')),
      PopupMenuItem(value: 'redo', enabled: _redoStack.isNotEmpty, child: const Text('Refazer')),
      const PopupMenuItem(value: 'batch', child: Text('Adicionar vários tópicos')),
      PopupMenuItem(value: 'duplicate', enabled: _selectedNodeId != null, child: const Text('Copiar ramo para outro tópico')),
      PopupMenuItem(value: 'move', enabled: _selectedNodeId != null && _nodeById(_selectedNodeId!)?['isRoot'] != true, child: const Text('Mover ramo para outro tópico')),
      PopupMenuItem(value: 'focus', enabled: _selectedNodeId != null, child: const Text('Focar neste ramo')),
      if (widget.api == MindMapApi.triforce) ...[
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'business', child: Text('Vincular empresa / infraestrutura')),
        PopupMenuItem(value: 'action', enabled: _selectedNodeId != null, child: const Text('Criar oportunidade / plano de ação')),
        PopupMenuItem(value: 'mentor', enabled: _selectedNodeId != null, child: const Text('Desenvolver com o Mentor')),
        const PopupMenuItem(value: 'versions', child: Text('Histórico de versões')),
      ],
      const PopupMenuDivider(),
      const PopupMenuItem(value: 'reload', child: Text('Reabrir versão do servidor')),
    ],
  );

  Future<void> _searchNodes() async {
    final id = await _pickMapOption(title: 'Buscar tópico',
      items: _nodes.map((n) => n['id'] as String).toList(),
      labelOf: (id) => _nodeById(id)?['text']?.toString() ?? 'Sem título');
    if (id == null || !mounted) return;
    _change(() { _listMode = false; _focusRootId = null; });
    _focusNode(id);
  }

  Future<void> _duplicateBranch() async {
    final source = _selectedNodeId;
    if (source == null) return;
    final ids = {source, ..._descendantsOf(source)};
    final target = await _pickMapOption(title: 'Copiar ramo para',
      items: _nodes.map((n) => n['id'] as String).where((id) => !ids.contains(id)).toList(),
      labelOf: (id) => _nodeById(id)?['text']?.toString() ?? 'Sem título');
    if (!mounted || target == null) return;
    final mapping = {for (final id in ids) id: _FlowOSMindMapEditorScreenState._uuid.v4()};
    final copies = _deepCopyNodeList(_nodes.where((n) => ids.contains(n['id'])).toList());
    final edges = _deepCopyNodeList(_edges.where((e) => ids.contains(e['to'])).toList());
    _pushUndo();
    _change(() {
      for (final n in copies) {
        n['id'] = mapping[n['id']]; n['isRoot'] = false;
        n.remove('businessOpportunityId');
        n.remove('fixed');
        n['x'] = ((n['x'] as num?) ?? 0) + 80;
        n['y'] = ((n['y'] as num?) ?? 0) + 80;
        if (n['id'] == mapping[source]) n['text'] = '${n['text']} (cópia)';
      }
      _nodes.addAll(copies);
      for (final edge in edges) {
        edge['from'] = mapping[edge['from']] ?? edge['from']; edge['to'] = mapping[edge['to']];
        _edges.add(edge);
      }
      _edges.add({'from': target, 'to': mapping[source]});
      _selectedNodeId = mapping[source];
    });
    _markDirty();
  }

  Future<void> _moveBranch() async {
    final source = _selectedNodeId;
    if (source == null || _nodeById(source)?['isRoot'] == true || _nodeById(source)?['fixed'] == true) return;
    final excluded = {source, ..._descendantsOf(source)};
    final parent = await _pickMapOption(title: 'Mover ramo para',
      items: _nodes.map((n) => n['id'] as String).where((id) => !excluded.contains(id)).toList(),
      labelOf: (id) => _nodeById(id)?['text']?.toString() ?? 'Sem título');
    if (!mounted || parent == null) return;
    Map<String, dynamic>? edge;
    for (final candidate in _edges) {
      if (candidate['to'] == source) { edge = candidate; break; }
    }
    if (edge == null || edge['from'] == parent) return;
    final selectedEdge = edge;
    _pushUndo();
    _change(() { selectedEdge['from'] = parent; _relayoutTree(); });
    _markDirty();
    await _save();
  }
}
