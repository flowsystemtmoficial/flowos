import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/features/imobgrowth/data/imob_erp.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// Cadastro de proprietário, inquilino ou fiador. Devolve o id salvo (nulo se cancelar).
Future<String?> showErpPersonDialog(BuildContext context, {ErpPerson? person, String name = '', String phone = '', String email = ''}) =>
    showDialog<String>(context: context, builder: (_) => _PersonDialog(person: person, name: name, phone: phone, email: email));

class _PersonDialog extends ConsumerStatefulWidget {
  final ErpPerson? person;
  final String name, phone, email;
  const _PersonDialog({this.person, required this.name, required this.phone, required this.email});

  @override
  ConsumerState<_PersonDialog> createState() => _PersonDialogState();
}

class _PersonDialogState extends ConsumerState<_PersonDialog> {
  late final _fields = {
    'name': ('Nome', TextEditingController(text: widget.person?.name ?? widget.name)),
    'document': ('CPF ou CNPJ', TextEditingController(text: widget.person?.document ?? '')),
    'phone': ('WhatsApp', TextEditingController(text: widget.person?.phone ?? widget.phone)),
    'email': ('E-mail', TextEditingController(text: widget.person?.email ?? widget.email)),
    'pixKey': ('Chave Pix (para repasse)', TextEditingController(text: widget.person?.pixKey ?? '')),
    'address': ('Endereço', TextEditingController(text: widget.person?.address ?? '')),
  };
  bool _saving = false;

  @override
  void dispose() {
    for (final (_, c) in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final saved = await ref.read(imobErpRepositoryProvider).run('imob:erpSavePerson', {
        'id': ?widget.person?.id,
        'notes': widget.person?.notes,
        for (final e in _fields.entries) e.key: e.value.$2.text.trim(),
      }) as Map;
      ref.invalidate(erpOptionsProvider);
      // Espera a lista nova para o campo já conseguir selecionar a pessoa.
      await ref.read(erpOptionsProvider.future);
      if (mounted) Navigator.pop(context, '${saved['_id'] ?? saved['id']}');
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      imobSnack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.person == null ? 'Nova pessoa' : 'Editar pessoa'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final (label, controller) in _fields.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextField(controller: controller, decoration: imobInput(context, label)),
                ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: _saving ? null : _save, child: const Text('Salvar')),
        ],
      );
}

/// Seletor de pessoa com atalhos para cadastrar e editar.
class ErpPersonField extends StatelessWidget {
  final String label;
  final String? value;
  final List<ErpPerson> people;
  final ValueChanged<String?> onChanged;

  /// Preenchem o cadastro novo (proprietário já informado na captação do imóvel).
  final String suggestedName, suggestedPhone, suggestedEmail;
  const ErpPersonField({
    super.key,
    required this.label,
    required this.value,
    required this.people,
    required this.onChanged,
    this.suggestedName = '',
    this.suggestedPhone = '',
    this.suggestedEmail = '',
  });

  @override
  Widget build(BuildContext context) {
    final selected = people.where((p) => p.id == value).firstOrNull;
    return Row(children: [
      Expanded(
        child: ErpSelect(label: label, value: value, options: {for (final p in people) p.id: p.name}, onChanged: onChanged),
      ),
      if (selected != null)
        IconButton(
          tooltip: 'Editar pessoa',
          onPressed: () => showErpPersonDialog(context, person: selected),
          icon: const Icon(Icons.edit_outlined),
        ),
      IconButton(
        tooltip: 'Nova pessoa',
        onPressed: () async {
          final id = await showErpPersonDialog(context, name: suggestedName, phone: suggestedPhone, email: suggestedEmail);
          if (id != null) onChanged(id);
        },
        icon: const Icon(Icons.person_add_alt_1_rounded),
      ),
    ]);
  }
}
