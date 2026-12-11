part of 'flowos_mindmap_editor_screen.dart';

extension _MindMapBusinessTools on _FlowOSMindMapEditorScreenState {
  Future<void> _linkBusiness() async {
    try {
      final data = await ref.read(businessRepositoryProvider).listar();
      if (!mounted) return;
      final id = await _pickMapOption(title: 'Empresa / infraestrutura',
        items: data.infrastructures.map((i) => i.id).toList(),
        labelOf: (id) { final item = data.infrastructures.firstWhere((i) => i.id == id);
          return '${item.name} · ${item.client}'; });
      if (!mounted || id == null) return;
      final item = data.infrastructures.firstWhere((i) => i.id == id);
      _pushUndo();
      _change(() => _tools['business'] = {'infrastructureId': id, 'name': item.name, 'client': item.client});
      _markDirty();
      await _save();
      if (mounted && !_dirty) _learningMessage('Mapa vinculado a ${item.name}.');
    } catch (e) { if (mounted) _learningMessage('Não foi possível vincular: $e'); }
  }

  Future<void> _createBusinessAction() async {
    final nodeId = _selectedNodeId;
    if (nodeId == null) return;
    if (_tools['business'] is! Map) await _linkBusiness();
    if (!mounted || _tools['business'] is! Map) return;
    final node = _nodeById(nodeId);
    if (node == null) return;
    final responsible = TextEditingController();
    final plan = TextEditingController(text: node['text']?.toString() ?? '');
    final metric = TextEditingController();
    DateTime? due;
    final accepted = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) => AlertDialog(title: const Text('Oportunidade e plano de ação'),
        content: SizedBox(width: 480, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${node['text']}'),
          TextField(controller: responsible, maxLength: 160, decoration: const InputDecoration(labelText: 'Responsável')),
          TextField(controller: plan, maxLines: 4, maxLength: 4000, decoration: const InputDecoration(labelText: 'Próximo passo / plano de ação')),
          TextField(controller: metric, maxLength: 1000, decoration: const InputDecoration(labelText: 'Indicador de resultado')),
          TextButton.icon(icon: const Icon(Icons.event), label: Text(due == null ? 'Definir prazo' : '${due!.day}/${due!.month}/${due!.year}'),
            onPressed: () async { final date = await showDatePicker(context: ctx,
              initialDate: due ?? DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2100));
              if (ctx.mounted && date != null) update(() => due = date); }),
          const Text('Será criada na matriz do Business como rascunho, para avaliar impacto e prioridade.'),
        ]))),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Criar no Business'))],
      )));
    final details = {'responsible': responsible.text.trim(), 'action_plan': plan.text.trim(), 'metric': metric.text.trim()};
    await Future<void>.delayed(const Duration(milliseconds: 300));
    responsible.dispose(); plan.dispose(); metric.dispose();
    if (!mounted || accepted != true) return;
    try {
      await _save();
      if (_dirty || !mounted) return;
      final result = await ref.read(convexClientProvider).mutation(widget.api.path('createOpportunity'), {
        'mapId': widget.mapId, 'nodeId': nodeId, 'details': details,
        'dueDate': due?.toIso8601String().substring(0, 10),
      }) as Map;
      if (!mounted) return;
      // The server links the source and target atomically. Fetch its revision.
      await _fetchMap();
      ref.invalidate(businessProvider);
      if (mounted) _learningMessage(result['existing'] == true
        ? 'Este tópico já possui uma oportunidade no Business.' : 'Oportunidade criada e vinculada ao tópico.');
    } catch (e) { if (mounted) _learningMessage('Não foi possível criar a oportunidade: $e'); }
  }
}
