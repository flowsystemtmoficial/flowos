import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/business.dart';
import 'alinhamento_theme.dart';
import 'business_forms.dart';

class BizStageEditor extends ConsumerStatefulWidget {
  final Map<String, dynamic>? stage;
  final List<Map<String, dynamic>> stages;
  const BizStageEditor({super.key, this.stage, required this.stages});
  @override
  ConsumerState<BizStageEditor> createState() => _BizStageEditorState();
}

class _BizStageEditorState extends ConsumerState<BizStageEditor> {
  final _form = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _fields;
  late List<Map<String, String>> _edges;
  String _agent = '';

  @override
  void initState() {
    super.initState();
    _fields = {
      for (final key in ['name', 'instructions', 'material', 'target', 'basis'])
        key: TextEditingController(text: widget.stage?[key]?.toString() ?? ''),
    };
    _agent = widget.stage?['agent_id']?.toString() ?? '';
    _edges = [
      for (final edge in widget.stage?['transitions'] as List? ?? [])
        {
          'to': edge['to'].toString(),
          'condition': edge['condition'].toString(),
        },
    ];
  }

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final agents = ref.read(businessProvider).value?.agents ?? [];
    if (_agent.isNotEmpty && !agents.any((a) => a.id == _agent)) _agent = '';
    Navigator.pop(context, {
      'id':
          widget.stage?['id'] ??
          'etapa_${DateTime.now().microsecondsSinceEpoch}',
      for (final key in ['name', 'instructions', 'material', 'basis'])
        key: _fields[key]!.text.trim(),
      'target': _fields['target']!.text.trim().isEmpty
          ? null
          : double.parse(_fields['target']!.text.replaceAll(',', '.')),
      'agent_id': _agent.isEmpty ? null : _agent,
      if (widget.stage?['position'] != null)
        'position': widget.stage!['position'],
      'transitions': _edges,
    });
  }

  @override
  Widget build(BuildContext context) {
    final agents = ref.watch(businessProvider).value?.agents ?? [];
    final availableAgent = agents.any((a) => a.id == _agent) ? _agent : '';
    return AlertDialog(
      backgroundColor: kAlnSurfaceAlt,
      title: const Text('Configurar etapa'),
      content: SizedBox(
        width: 580,
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                bizField(
                  _fields['name']!,
                  'Nome',
                  validator: (v) =>
                      v == null || v.trim().isEmpty || v.trim().length > 160
                      ? 'Informe um nome de até 160 caracteres.'
                      : null,
                ),
                bizField(
                  _fields['instructions']!,
                  'Ações / perguntas estratégicas',
                  maxLines: 4,
                ),
                bizField(
                  _fields['target']!,
                  'Meta mínima (%) · opcional',
                  keyboard: TextInputType.number,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return null;
                    final n = double.tryParse(v.replaceAll(',', '.'));
                    return n == null || !n.isFinite || n < 0 || n > 100
                        ? 'Use um percentual entre 0 e 100.'
                        : null;
                  },
                ),
                bizField(_fields['basis']!, 'Base de cálculo da meta'),
                bizDropdown<String>(
                  label: 'Agente de IA responsável',
                  value: availableAgent,
                  items: ['', for (final a in agents) a.id],
                  labelOf: (id) => id.isEmpty
                      ? 'Sem agente'
                      : agents.firstWhere((a) => a.id == id).name,
                  onChanged: (id) => setState(() => _agent = id!),
                ),
                TextButton.icon(
                  onPressed: () => showDialog(
                    context: context,
                    builder: (_) => const BizAgentDialog(),
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text('Cadastrar agente de IA'),
                ),
                bizField(
                  _fields['material']!,
                  'Scripts, copy, documentação do produto e links',
                  maxLines: 5,
                ),
                Text(
                  'Próximas etapas e condições',
                  style: alnText(14, weight: FontWeight.w700),
                ),
                for (var i = 0; i < _edges.length; i++)
                  Column(
                    key: ObjectKey(_edges[i]),
                    children: [
                      bizDropdown<String>(
                        label: 'Destino',
                        value: _edges[i]['to']!,
                        items: [
                          for (final stage in widget.stages)
                            stage['id'].toString(),
                        ],
                        labelOf: (id) => widget.stages
                            .firstWhere((s) => s['id'] == id)['name']
                            .toString(),
                        onChanged: (id) =>
                            setState(() => _edges[i]['to'] = id!),
                      ),
                      TextFormField(
                        initialValue: _edges[i]['condition'],
                        decoration: const InputDecoration(
                          labelText: 'Condição (ex.: reengajou, não comprou)',
                        ),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Informe a condição.'
                            : null,
                        onChanged: (v) => _edges[i]['condition'] = v,
                      ),
                      TextButton(
                        onPressed: () => setState(() => _edges.removeAt(i)),
                        child: const Text('Remover caminho'),
                      ),
                    ],
                  ),
                TextButton.icon(
                  onPressed: widget.stages.isEmpty || _edges.length >= 8
                      ? null
                      : () => setState(
                          () => _edges.add({
                            'to': widget.stages.first['id'].toString(),
                            'condition': '',
                          }),
                        ),
                  icon: const Icon(Icons.add),
                  label: const Text('Adicionar caminho'),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _save, child: const Text('Aplicar etapa')),
      ],
    );
  }
}
