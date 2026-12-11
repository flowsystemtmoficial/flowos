import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/business.dart';
import '../data/business_system.dart';
import 'alinhamento_theme.dart';
import 'business_widgets.dart';
import 'business_system_editor.dart';
import 'business_system_map.dart';
import 'business_stage_editor.dart';

class BizSystems extends StatelessWidget {
  final BusinessData data;
  const BizSystems({super.key, required this.data});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'Sistemas · mapa de crescimento',
        style: alnText(20, weight: FontWeight.w800),
      ),
      const SizedBox(height: 6),
      Text(
        'Desenhe aquisição, vendas, retenção e operação. Vincule os mapas aos clientes na jornada; o desenho documenta o processo e não ativa sua execução.',
        style: alnText(13, color: kAlnTextSec),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          FilledButton.icon(
            onPressed: () => showDialog(
              context: context,
              builder: (_) => const BizSystemEditor(useTemplate: true),
            ),
            icon: const Icon(Icons.account_tree_rounded),
            label: const Text('Adicionar funil de leads'),
          ),
          OutlinedButton.icon(
            onPressed: () => showDialog(
              context: context,
              builder: (_) => const BizSystemEditor(),
            ),
            icon: const Icon(Icons.add),
            label: const Text('Novo sistema'),
          ),
        ],
      ),
      const SizedBox(height: 16),
      if (data.systems.isEmpty)
        BizCard(
          color: kBizCyan,
          child: Text(
            'Comece com Aquisição e Qualificação de Leads ou crie seu próprio processo.',
            style: alnText(14),
          ),
        ),
      for (final system in data.systems)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _SystemCard(
            key: ValueKey(system.id),
            system: system,
            data: data,
          ),
        ),
    ],
  );
}

class _SystemCard extends ConsumerStatefulWidget {
  final BizSystem system;
  final BusinessData data;
  const _SystemCard({super.key, required this.system, required this.data});

  @override
  ConsumerState<_SystemCard> createState() => _SystemCardState();
}

class _SystemCardState extends ConsumerState<_SystemCard> {
  late List<Map<String, dynamic>> _stages;
  Future<void> _saveQueue = Future.value();
  int _pending = 0;
  bool _saveFailed = false;
  BizSystem get system => widget.system;
  BusinessData get data => widget.data;
  BizSystem get currentSystem => BizSystem.fromJson({
    'id': system.id,
    'name': system.name,
    'description': system.description,
    'status': system.status,
    'stages': _stages,
  });

  @override
  void initState() {
    super.initState();
    _stages = [...system.stages];
  }

  @override
  void didUpdateWidget(covariant _SystemCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.system != widget.system && _pending == 0 && !_saveFailed) {
      _stages = [...system.stages];
    }
  }

  Future<void> _saveStages() {
    final repository = ref.read(businessRepositoryProvider);
    final payload = {
      'name': system.name,
      'description': system.description,
      'status': system.status,
      'stages': [..._stages],
    };
    final id = system.id;
    setState(() {
      _pending++;
      _saveFailed = false;
    });
    _saveQueue = _saveQueue.then((_) async {
      try {
        await repository.salvar('system', payload, id: id);
        if (mounted && _pending == 1) setState(() => _saveFailed = false);
      } catch (error) {
        if (mounted) {
          setState(() => _saveFailed = true);
          avisoBiz(
            context,
            'Não foi possível salvar a posição. Tente novamente. $error',
          );
        }
      } finally {
        if (mounted) setState(() => _pending--);
      }
    });
    return _saveQueue;
  }

  void _moveStage(int index, Offset position) {
    if (!mounted) return;
    setState(() {
      _stages = [..._stages];
      _stages[index] = {
        ..._stages[index],
        'position': {'x': position.dx, 'y': position.dy},
      };
    });
    _saveStages();
  }

  Future<void> _remove(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Excluir sistema?'),
        content: Text(system.name),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ref.read(businessRepositoryProvider).remover('system', system.id);
      ref.invalidate(businessProvider);
    } catch (error) {
      if (context.mounted) avisoBiz(context, error.toString());
    }
  }

  Future<void> _editStage(
    BuildContext context,
    WidgetRef ref,
    int index,
  ) async {
    final stage = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => BizStageEditor(stage: _stages[index], stages: _stages),
    );
    if (stage == null) return;
    if (!mounted) return;
    setState(() {
      _stages = [..._stages];
      _stages[index] = stage;
    });
    await _saveStages();
  }

  @override
  Widget build(BuildContext context) => BizCard(
    color: kBizCyan,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                system.name,
                style: alnText(17, weight: FontWeight.w800),
              ),
            ),
            IconButton(
              tooltip: 'Editar sistema',
              onPressed: () => showDialog(
                context: context,
                builder: (_) => BizSystemEditor(system: currentSystem),
              ),
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'Excluir sistema',
              onPressed: () => _remove(context, ref),
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
        Text(
          '${system.status} · ${system.stages.length} etapas',
          style: alnText(12, color: kBizCyan),
        ),
        if (system.description.isNotEmpty)
          Text(system.description, style: alnText(13, color: kAlnTextSec)),
        const SizedBox(height: 10),
        if (_pending > 0)
          Text('Salvando posições…', style: alnText(12, color: kBizCyan)),
        if (_saveFailed && _pending == 0)
          TextButton.icon(
            onPressed: _saveStages,
            icon: const Icon(Icons.refresh),
            label: const Text('Tentar salvar novamente'),
          ),
        BizSystemMap(
          stages: _stages,
          agents: data.agents,
          onEdit: (index) => _editStage(context, ref, index),
          onMove: _moveStage,
          autoSave: true,
        ),
      ],
    ),
  );
}
