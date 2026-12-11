import 'package:flutter/material.dart';

typedef CreativeField = ({String key, String label, bool required});

Future<Map<String, String>?> showCreativeForm(
  BuildContext context, {
  required String title,
  required List<CreativeField> fields,
  Map<String, dynamic> initial = const {},
  bool outcome = false,
}) => showDialog<Map<String, String>>(
  context: context,
  builder: (_) => _CreativeForm(
    title: title,
    fields: fields,
    initial: initial,
    outcome: outcome,
  ),
);

class _CreativeForm extends StatefulWidget {
  final String title;
  final List<CreativeField> fields;
  final Map<String, dynamic> initial;
  final bool outcome;
  const _CreativeForm({
    required this.title,
    required this.fields,
    required this.initial,
    required this.outcome,
  });
  @override
  State<_CreativeForm> createState() => _CreativeFormState();
}

class _CreativeFormState extends State<_CreativeForm> {
  final _form = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _controllers;
  late String _outcome;
  @override
  void initState() {
    super.initState();
    _controllers = {
      for (final f in widget.fields)
        f.key: TextEditingController(
          text: widget.initial[f.key]?.toString() ?? '',
        ),
    };
    _outcome = widget.initial['outcome']?.toString() ?? 'pendente';
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: const Color(0xED1F2833),
    title: Text(widget.title),
    content: SizedBox(
      width: 520,
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final f in widget.fields)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: TextFormField(
                    controller: _controllers[f.key],
                    minLines: 1,
                    maxLines: 4,
                    decoration: InputDecoration(
                      labelText: f.label,
                      border: const OutlineInputBorder(),
                    ),
                    validator: (v) => f.required && (v ?? '').trim().isEmpty
                        ? 'Preencha este campo.'
                        : null,
                  ),
                ),
              if (widget.outcome)
                DropdownButtonFormField<String>(
                  initialValue: _outcome,
                  decoration: const InputDecoration(
                    labelText: 'Avaliação do resultado',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'pendente',
                      child: Text('Ainda não avaliado'),
                    ),
                    DropdownMenuItem(
                      value: 'positivo',
                      child: Text('Deu certo'),
                    ),
                    DropdownMenuItem(
                      value: 'parcial',
                      child: Text('Deu certo parcialmente'),
                    ),
                    DropdownMenuItem(
                      value: 'negativo',
                      child: Text('Deu errado'),
                    ),
                  ],
                  onChanged: (v) => _outcome = v!,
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
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(context, {
              for (final e in _controllers.entries) e.key: e.value.text.trim(),
              if (widget.outcome) 'outcome': _outcome,
            });
          }
        },
        child: const Text('Registrar'),
      ),
    ],
  );
}
