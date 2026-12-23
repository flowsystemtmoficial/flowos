part of 'flowos_mindmap_editor_screen.dart';

extension _MindMapPersistence on _FlowOSMindMapEditorScreenState {
  Map<String, dynamic> _document() => jsonDecode(jsonEncode({
    ..._documentExtras, 'nodes': _nodes, 'edges': _edges,
    'background': _background, 'tools': _tools,
  })) as Map<String, dynamic>;

  String get _draftKey => 'mindmap-draft:${widget.api.prefixo}:$_draftOwner:${widget.mapId}';

  Future<void> _storeDraft() async {
    if (_draftOwner.isEmpty) return;
    final value = jsonEncode({'data': _document(), 'revision': _serverRevision,
      'savedAt': DateTime.now().toIso8601String()});
    _draftWrites = _draftWrites.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setString(_draftKey, value)) throw StateError('Falha no rascunho');
    }).catchError((Object error) {
      if (mounted) _change(() => _saveWarning = 'Rascunho local indisponível. Salve antes de sair.');
    });
    await _draftWrites;
  }

  Future<void> _recoverDraft() async {
    if (_draftChecked || _draftOwner.isEmpty) return;
    _draftChecked = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_draftKey);
      if (raw == null || !mounted) return;
      final draft = jsonDecode(raw) as Map;
      if (jsonEncode(draft['data']) == jsonEncode(_document())) return;
      final restore = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Recuperar rascunho?'),
        content: const Text('Há alterações neste aparelho que podem não estar no servidor. Você pode recuperá-las ou manter a versão do servidor.'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Usar servidor')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Recuperar'))],
      ));
      if (!mounted || restore == null) return;
      if (restore) {
        _pushUndo();
        _change(() => _hydrate({'title': _title, 'data': draft['data']}));
        _markDirty();
      } else {
        await prefs.remove(_draftKey);
      }
    } catch (_) {
      if (mounted) _change(() => _saveWarning = 'Não foi possível recuperar o rascunho local.');
    }
  }

  Future<void> _saveDocument() async {
    if (_saveFuture != null) {
      await _saveFuture;
      if (!_dirty || !mounted || _saveWarning != null) return;
    }
    if (!_dirty || !mounted) return;
    final pending = _flushDocument();
    _saveFuture = pending;
    try { await pending; } finally { _saveFuture = null; }
  }

  Future<void> _flushDocument() async {
    _change(() { _saving = true; _saveWarning = null; });
    try {
      while (_dirty && mounted) {
        final generation = _editGeneration;
        final data = _document();
        await _storeDraft();
        final result = await ref.read(convexClientProvider).mutation(widget.api.path('update'), {
          'mapId': widget.mapId, 'data': data,
          if (widget.api == MindMapApi.triforce) 'expectedRevision': _serverRevision,
        });
        if (result is Map) _serverRevision = (result['revision'] as num?)?.toInt() ?? _serverRevision;
        // Mapa de infra: o menu lê os produtos daqui.
        if (mounted && '${data['source']}'.startsWith('infra:')) ref.invalidate(infraProductsProvider);
        if (generation == _editGeneration) {
          _dirty = false;
          await _draftWrites;
          final prefs = await SharedPreferences.getInstance();
          // A new edit may have arrived while opening local storage.
          if (generation == _editGeneration) await prefs.remove(_draftKey);
        }
      }
    } catch (error) {
      if (mounted) _change(() => _saveWarning = 'Alterações pendentes: $error');
    } finally {
      if (mounted) _change(() => _saving = false);
    }
  }

  Future<void> _showVersions() async {
    try {
      final rows = await ref.read(convexClientProvider).query(widget.api.path('versions'), {'mapId': widget.mapId}) as List;
      if (!mounted) return;
      final picked = await showDialog<Map>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Histórico de versões'),
        content: SizedBox(width: 460, height: 330, child: rows.isEmpty
          ? const Text('As próximas alterações aparecerão aqui.')
          : ListView.builder(itemCount: rows.length, itemBuilder: (_, i) {
            final row = rows[i] as Map;
            return ListTile(title: Text('Versão ${row['revision']}'),
              subtitle: Text('${row['created_at'] ?? row['createdAt']}'),
              onTap: () => Navigator.pop(ctx, row));
          })),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fechar'))],
      ));
      if (picked == null || !mounted) return;
      final version = await ref.read(convexClientProvider).query(widget.api.path('version'), {
        'mapId': widget.mapId, 'revision': picked['revision'],
      }) as Map;
      if (!mounted) return;
      final accept = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Restaurar esta versão?'),
        content: Text('${((version['data'] as Map)['nodes'] as List).length} tópicos. A versão atual continuará no histórico após salvar.'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Restaurar'))],
      ));
      if (accept != true || !mounted) return;
      _pushUndo();
      _change(() => _hydrate({'title': _title, 'data': version['data']}));
      _markDirty();
    } catch (e) { if (mounted) _learningMessage('Não foi possível abrir o histórico: $e'); }
  }
}
