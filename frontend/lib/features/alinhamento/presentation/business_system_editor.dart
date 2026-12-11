import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/business.dart';
import '../data/business_system.dart';
import 'alinhamento_theme.dart';
import 'business_forms.dart';
import 'business_widgets.dart';
import 'business_stage_editor.dart';
import 'business_system_map.dart';

class BizSystemEditor extends ConsumerStatefulWidget {
  final BizSystem? system;
  final bool useTemplate;
  const BizSystemEditor({super.key, this.system, this.useTemplate = false});
  @override
  ConsumerState<BizSystemEditor> createState() => _BizSystemEditorState();
}

class _BizSystemEditorState extends ConsumerState<BizSystemEditor> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name, _description;
  late List<Map<String, dynamic>> _stages;
  late String _status;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(
      text:
          widget.system?.name ??
          (widget.useTemplate ? 'Aquisição e Qualificação de Leads' : ''),
    );
    _description = TextEditingController(
      text: widget.system?.description ?? '',
    );
    _status = widget.system?.status ?? 'rascunho';
    _stages = [
      for (final stage
          in widget.system?.stages ??
              (widget.useTemplate
                  ? leadSystemTemplate()
                  : <Map<String, dynamic>>[]))
        Map<String, dynamic>.from(jsonDecode(jsonEncode(stage)) as Map),
    ];
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_stages.isEmpty) {
      avisoBiz(context, 'Adicione pelo menos uma etapa.');
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(businessRepositoryProvider).salvar('system', {
        'name': _name.text.trim(),
        'description': _description.text.trim(),
        'status': _status,
        'stages': _stages,
      }, id: widget.system?.id);
      ref.invalidate(businessProvider);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) avisoBiz(context, error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editStage([int? index]) async {
    final stage = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => BizStageEditor(
        stage: index == null ? null : _stages[index],
        stages: _stages,
      ),
    );
    if (stage == null || !mounted) return;
    setState(() {
      if (index == null) {
        _stages.add(stage);
      } else {
        _stages[index] = stage;
      }
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: kAlnSurfaceAlt,
    title: Text(
      widget.system == null ? 'Adicionar sistema' : 'Editar sistema',
      style: alnText(18, weight: FontWeight.w800),
    ),
    content: SizedBox(
      width: 1100,
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              bizField(
                _name,
                'Nome do sistema',
                validator: (v) =>
                    v == null || v.trim().isEmpty || v.trim().length > 160
                    ? 'Informe um nome de até 160 caracteres.'
                    : null,
              ),
              bizField(_description, 'Descrição', maxLines: 3),
              bizDropdown<String>(
                label: 'Estado da configuração',
                value: _status,
                items: const [
                  'rascunho',
                  'configurando',
                  'pausada',
                  'arquivada',
                ],
                labelOf: (s) => s,
                onChanged: _saving ? null : (s) => setState(() => _status = s!),
              ),
              Text(
                'Etapas e caminhos · percentuais são metas, não resultados medidos.',
                style: alnText(12, color: kAlnTextSec),
              ),
              const SizedBox(height: 12),
              if (_stages.isNotEmpty)
                BizSystemMap(
                  stages: _stages,
                  agents: ref.watch(businessProvider).value?.agents ?? [],
                  onEdit: _saving ? null : (index) => _editStage(index),
                  onMove: _saving
                      ? null
                      : (index, position) => setState(() {
                          _stages = [..._stages];
                          _stages[index] = {
                            ..._stages[index],
                            'position': {'x': position.dx, 'y': position.dy},
                          };
                        }),
                ),
              ExpansionTile(
                title: const Text('Organizar etapas'),
                children: [
                  for (var i = 0; i < _stages.length; i++)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${i + 1}. ${_stages[i]['name']}',
                        style: alnText(14),
                      ),
                      subtitle: Text(
                        '${(_stages[i]['transitions'] as List).length} caminhos de saída',
                        style: alnText(11, color: kAlnTextSec),
                      ),
                      onTap: _saving ? null : () => _editStage(i),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Mover etapa para cima',
                            onPressed: _saving || i == 0
                                ? null
                                : () => setState(() {
                                    final stage = _stages.removeAt(i);
                                    _stages.insert(i - 1, stage);
                                  }),
                            icon: const Icon(Icons.arrow_upward, size: 18),
                          ),
                          IconButton(
                            tooltip: 'Mover etapa para baixo',
                            onPressed: _saving || i == _stages.length - 1
                                ? null
                                : () => setState(() {
                                    final stage = _stages.removeAt(i);
                                    _stages.insert(i + 1, stage);
                                  }),
                            icon: const Icon(Icons.arrow_downward, size: 18),
                          ),
                          IconButton(
                            tooltip: 'Remover etapa',
                            onPressed: _saving
                                ? null
                                : () => setState(() {
                                    final id = _stages.removeAt(i)['id'];
                                    for (final stage in _stages) {
                                      (stage['transitions'] as List)
                                          .removeWhere(
                                            (edge) => edge['to'] == id,
                                          );
                                    }
                                  }),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              TextButton.icon(
                onPressed: _saving || _stages.length >= 40
                    ? null
                    : () => _editStage(),
                icon: const Icon(Icons.add),
                label: const Text('Adicionar etapa'),
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: Text(_saving ? 'Salvando…' : 'Salvar sistema'),
      ),
    ],
  );
}
