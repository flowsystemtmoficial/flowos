part of 'flowos_mindmap_editor_screen.dart';

extension _MindMapOutline on _FlowOSMindMapEditorScreenState {
  List<(Map<String, dynamic>, int)> _outlineRows() {
    final rows = <(Map<String, dynamic>, int)>[];
    final seen = <String>{};
    final byId = {for (final node in _nodes) node['id'] as String: node};
    final children = <String, List<String>>{};
    final parented = <String>{};
    for (final edge in _edges) {
      (children[edge['from'] as String] ??= []).add(edge['to'] as String);
      parented.add(edge['to'] as String);
    }
    void visit(String id, int depth) {
      if (!seen.add(id) || !byId.containsKey(id)) return;
      rows.add((byId[id]!, depth));
      for (final child in children[id] ?? <String>[]) { visit(child, depth + 1); }
    }
    if (_focusRootId != null) { visit(_focusRootId!, 0); }
    else {
      for (final id in byId.keys.where((id) => !parented.contains(id))) { visit(id, 0); }
      for (final id in byId.keys) { visit(id, 0); }
    }
    return rows.where((row) => '${row.$1['text']} ${row.$1['description'] ?? ''} ${row.$1['bullets'] ?? ''}'.toLowerCase().contains(_searchText.toLowerCase())).toList();
  }

  Widget _buildOutline() {
    if (_isLoading || _errorMsg != null) return _buildBody();
    final rows = _outlineRows();
    return Column(children: [
      Padding(padding: const EdgeInsets.all(12), child: TextField(
        decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Buscar no texto dos tópicos'),
        onChanged: (text) => _change(() => _searchText = text),
      )),
      Expanded(child: ListView.builder(padding: const EdgeInsets.only(bottom: 170),
        itemCount: rows.length, itemBuilder: (_, index) {
          final (node, depth) = rows[index];
          final id = node['id'] as String;
          return Padding(padding: EdgeInsets.only(left: math.min(depth, 5) * 16.0),
            child: ListTile(selected: _selectedNodeId == id,
              leading: Icon(node['isRoot'] == true ? Icons.account_tree : Icons.subdirectory_arrow_right),
              title: Text(node['text']?.toString() ?? ''),
              subtitle: node['businessOpportunityId'] != null ? const Text('Vinculado ao Business') : null,
              onTap: () => _change(() => _selectedNodeId = id),
              onLongPress: () => _editNodeText(id),
              trailing: PopupMenuButton<String>(onSelected: (action) async {
                _change(() => _selectedNodeId = id);
                if (action == 'edit') await _quickEdit(id);
                if (action == 'child') _addChildNode(id);
                if (action == 'parent') await _reparent(id);
                if (action == 'up') _moveOutline(id, -1);
                if (action == 'down') _moveOutline(id, 1);
              }, itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Text('Editar texto')),
                const PopupMenuItem(value: 'child', child: Text('Adicionar subtópico')),
                if (node['isRoot'] != true) ...[
                  const PopupMenuItem(value: 'parent', child: Text('Mover para outro tópico')),
                  const PopupMenuItem(value: 'up', child: Text('Mover para cima')),
                  const PopupMenuItem(value: 'down', child: Text('Mover para baixo')),
                ],
              ])));
        })),
    ]);
  }

  Future<String?> _dictatedText(String title, String value) async {
    final controller = TextEditingController(text: value);
    final answer = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      title: Text(title), content: SizedBox(width: 500, child: TextField(controller: controller,
        autofocus: true, minLines: 2, maxLines: 10,
        decoration: InputDecoration(suffixIcon: DictationButton(controller: controller)))),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
        FilledButton(onPressed: () async {
          await DictationSession.shared.release(controller);
          if (ctx.mounted) Navigator.pop(ctx, controller.text.trim());
        }, child: const Text('Aplicar'))],
    ));
    await DictationSession.shared.release(controller);
    // Dialog exit animations can still reference its controller.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    controller.dispose();
    return answer;
  }

  Future<void> _quickEdit(String id) async {
    final text = await _dictatedText('Editar tópico', _nodeById(id)?['text']?.toString() ?? '');
    if (!mounted || text == null || text.isEmpty || _nodeById(id) == null) return;
    _pushUndo(); _change(() => _nodeById(id)!['text'] = text); _markDirty();
  }

  Future<void> _addBatch() async {
    final parent = _selectedNodeId ?? _nodes.first['id'] as String;
    final text = await _dictatedText('Um tópico por linha', '');
    if (!mounted || text == null || text.isEmpty || _nodeById(parent) == null) return;
    _pushUndo();
    _change(() {
      for (final line in text.split('\n').map((s) => s.trim()).where((s) => s.isNotEmpty)) {
        final id = _FlowOSMindMapEditorScreenState._uuid.v4();
        _nodes.add({'id': id, 'text': line, 'x': 0.0, 'y': 0.0, 'color': '#8B5CF6'});
        _edges.add({'from': parent, 'to': id});
      }
      _relayoutTree();
    });
    _markDirty();
  }

  Future<void> _reparent(String id) async {
    final excluded = {id, ..._descendantsOf(id)};
    final parent = await _pickMapOption(title: 'Mover para',
      items: _nodes.map((n) => n['id'] as String).where((n) => !excluded.contains(n)).toList(),
      labelOf: (id) => _nodeById(id)?['text']?.toString() ?? '');
    if (!mounted || parent == null) return;
    _pushUndo();
    _change(() { _edges.removeWhere((e) => e['to'] == id); _edges.add({'from': parent, 'to': id}); _relayoutTree(); });
    _markDirty();
  }

  void _moveOutline(String id, int direction) {
    final index = _edges.indexWhere((e) => e['to'] == id);
    if (index < 0) return;
    final siblings = _edges.where((e) => e['from'] == _edges[index]['from']).toList();
    final target = siblings.indexWhere((e) => e['to'] == id) + direction;
    if (target < 0 || target >= siblings.length) return;
    final other = _edges.indexOf(siblings[target]);
    _pushUndo();
    _change(() { final temp = _edges[index]; _edges[index] = _edges[other]; _edges[other] = temp; _relayoutTree(); });
    _markDirty();
  }
}
