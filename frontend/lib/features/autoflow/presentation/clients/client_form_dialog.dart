import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/autoflow_providers.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';

class ClientFormDialog extends ConsumerStatefulWidget {
  const ClientFormDialog({super.key, this.client});
  final AutoClient? client;

  @override
  ConsumerState<ClientFormDialog> createState() => _ClientFormDialogState();
}

class _ClientFormDialogState extends ConsumerState<ClientFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.client?.name);
  late final _phone = TextEditingController(text: widget.client?.phone);
  late final _email = TextEditingController(text: widget.client?.email);
  late final _cpf = TextEditingController(text: widget.client?.cpf);
  late final _notes = TextEditingController(text: widget.client?.notes);
  late String _type = widget.client?.type ?? 'buyer';
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _cpf, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final args = {
      'name': _name.text.trim(),
      'phone': _phone.text.trim(),
      'email': _email.text.trim(),
      'cpf': _cpf.text.trim(),
      'notes': _notes.text.trim(),
      'type': _type,
    };
    final api = ref.read(autoflowApiProvider);
    final client = widget.client;
    final ok = await guard(
      context,
      () async => client == null
          ? await api.run('clients:create', args)
          : await api.run('clients:update', {'id': client.id, ...args}),
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() => _saving = false);
    }
  }

  Widget _field(TextEditingController controller, String label, {TextInputType? type, int maxLines = 1}) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: TextFormField(
          controller: controller,
          keyboardType: type,
          maxLines: maxLines,
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
          validator: controller == _name ? (v) => (v?.trim().isEmpty ?? true) ? 'Obrigatório' : null : null,
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.client == null ? 'Novo cliente' : 'Editar cliente'),
      content: Form(
        key: _formKey,
        child: SizedBox(
          width: 360,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _field(_name, 'Nome'),
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: DropdownButtonFormField<String>(
                    initialValue: _type,
                    decoration: const InputDecoration(labelText: 'Tipo', border: OutlineInputBorder()),
                    items: [
                      for (final e in clientTypeLabels.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
                    ],
                    onChanged: (v) => _type = v ?? _type,
                  ),
                ),
                _field(_phone, 'Telefone', type: TextInputType.phone),
                _field(_email, 'E-mail', type: TextInputType.emailAddress),
                _field(_cpf, 'CPF'),
                _field(_notes, 'Observações', maxLines: 2),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: _saving ? null : _save, child: const Text('Salvar')),
      ],
    );
  }
}
