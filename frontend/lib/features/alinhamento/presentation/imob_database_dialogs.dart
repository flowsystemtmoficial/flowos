import 'package:flutter/material.dart';

import '../data/imob_database.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'clientes_cadastro.dart' show clienteSlugify;

/// Valor escolhido no editor. `value` nulo ou vazio limpa o campo.
class ImobDbEdit {
  final Object? value;
  const ImobDbEdit(this.value);
}

const _kMultiline = {'longtext', 'urls'};

/// Campo de um tipo de coluna, usado no editor de célula e no formulário de novo registro.
class _Field extends StatelessWidget {
  final ImobDbColumn column;
  final TextEditingController controller;

  /// Cliente da linha: limita os imóveis oferecidos.
  final String? group;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSubmit;

  const _Field({required this.column, required this.controller, this.group, this.onChanged, this.onSubmit});

  @override
  Widget build(BuildContext context) {
    final label = column.required && column.type != 'select' ? '${column.label} *' : column.label;
    if (column.type == 'select' || column.type == 'relation') {
      final options = [
        for (final o in column.options)
          if (o.group == null || group == null || o.group == group) o,
      ];
      final current = options.any((o) => o.value == controller.text) ? controller.text : '';
      return DropdownButtonFormField<String>(
        key: ValueKey('${column.key}-$group'),
        initialValue: current,
        isExpanded: true,
        dropdownColor: kAlnSurfaceAlt,
        decoration: alnInputDecoration(label: label),
        items: [
          const DropdownMenuItem(value: '', child: Text('—')),
          for (final o in options)
            DropdownMenuItem(value: o.value, child: Text(o.label, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (v) {
          controller.text = v ?? '';
          onChanged?.call(controller.text);
        },
      );
    }
    final multiline = _kMultiline.contains(column.type);
    final numeric = const {'int', 'number', 'money'}.contains(column.type);
    return TextField(
      controller: controller,
      autofocus: onSubmit != null,
      style: alnText(13),
      minLines: multiline ? 4 : 1,
      maxLines: multiline ? 12 : 1,
      keyboardType: numeric
          ? const TextInputType.numberWithOptions(decimal: true)
          : (multiline ? TextInputType.multiline : TextInputType.text),
      onSubmitted: multiline ? null : (_) => onSubmit?.call(),
      decoration: alnInputDecoration(
        label: label,
        hint: switch (column.type) {
          'date' => 'AAAA-MM-DD',
          'month' => 'AAAA-MM',
          'color' => '#RRGGBB',
          _ => null,
        },
      ).copyWith(
        suffixIcon: column.type != 'date'
            ? null
            : IconButton(
                icon: const Icon(Icons.calendar_today_rounded, size: 18),
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: DateTime.tryParse(controller.text) ?? DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null) controller.text = picked.toIso8601String().substring(0, 10);
                },
              ),
      ),
    );
  }
}

Future<ImobDbEdit?> showImobDbEditor(BuildContext context, ImobDbColumn column, Object? value, {String? group}) async {
  final controller = TextEditingController(text: '${value ?? ''}');
  final result = await showDialog<ImobDbEdit>(
    context: context,
    builder: (context) {
      void save() => Navigator.pop(context, ImobDbEdit(controller.text));
      return AlertDialog(
        backgroundColor: kAlnSurface,
        content: SizedBox(width: 420, child: _Field(column: column, controller: controller, group: group, onSubmit: save)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: save, child: const Text('Salvar')),
        ],
      );
    },
  );
  return result;
}

/// Leitura de um valor que não pode ser editado (inclusive JSON longo).
Future<void> showImobDbValue(BuildContext context, ImobDbColumn column, String text) => showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text(column.label, style: alnText(16, weight: FontWeight.w800)),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: SelectableText(text.isEmpty ? 'Vazio' : text, style: alnText(13)),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar'))],
      ),
    );

/// Formulário de novo registro. Devolve true quando gravou; o erro aparece sem perder o que foi digitado.
Future<bool> showImobDbNewRow(
  BuildContext context,
  ImobDbPage page,
  Future<void> Function(Map<String, Object?> values) save,
) async {
  final created = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _NewRowDialog(page: page, save: save),
  );
  return created == true;
}

class _NewRowDialog extends StatefulWidget {
  final ImobDbPage page;
  final Future<void> Function(Map<String, Object?> values) save;
  const _NewRowDialog({required this.page, required this.save});

  @override
  State<_NewRowDialog> createState() => _NewRowDialogState();
}

class _NewRowDialogState extends State<_NewRowDialog> {
  late final List<ImobDbColumn> _columns = [for (final c in widget.page.columns) if (c.creatable) c];
  late final Map<String, TextEditingController> _text = {
    for (final c in _columns) c.key: TextEditingController(),
  };
  final _checked = <String>{};
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.save({
        for (final c in _columns)
          if (c.type == 'bool' && _checked.contains(c.key))
            c.key: true
          else if (c.type != 'bool' && _text[c.key]!.text.trim().isNotEmpty)
            c.key: _text[c.key]!.text,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = '$e'.replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tenant = _text['tenant_id']?.text;
    return AlertDialog(
      backgroundColor: kAlnSurface,
      title: Text('Novo em ${widget.page.label}', style: alnText(16, weight: FontWeight.w800)),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final c in _columns)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: c.type == 'bool'
                    ? SwitchListTile(
                        title: Text(c.label, style: alnText(13)),
                        value: _checked.contains(c.key),
                        onChanged: (v) => setState(() => v ? _checked.add(c.key) : _checked.remove(c.key)),
                      )
                    : _Field(
                        column: c,
                        controller: _text[c.key]!,
                        group: tenant == null || tenant.isEmpty ? null : tenant,
                        onChanged: c.key == 'tenant_id'
                            ? (_) => setState(() => _text['property_id']?.clear())
                            : null,
                      ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!, style: alnText(13, color: Colors.redAccent)),
              ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancelar')),
        FilledButton(onPressed: _saving ? null : _submit, child: const Text('Criar')),
      ],
    );
  }
}

/// Confirmação de exclusão. Devolve o texto digitado (vazio quando não é exigido) ou nulo se cancelou.
Future<String?> showImobDbDelete(BuildContext context, ImobDbDeletePreview preview) {
  var typed = '';
  return showDialog<String>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        final blocked = preview.blocked;
        final ready = preview.requireText == null || typed.trim() == preview.requireText!.trim();
        return AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text('Excluir ${preview.title}', style: alnText(16, weight: FontWeight.w800)),
          content: SizedBox(
            width: 420,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (blocked != null)
                Text(blocked, style: alnText(13, color: Colors.redAccent))
              else ...[
                for (final (label, count) in preview.cascade) Text('$label: $count', style: alnText(13)),
                if (preview.warning != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(preview.warning!, style: alnText(13, color: kAlnGold)),
                  ),
                const SizedBox(height: 8),
                Text('A exclusão não pode ser desfeita pela tela.', style: alnText(12, color: kAlnTextSec)),
                if (preview.requireText != null) ...[
                  const SizedBox(height: 12),
                  TextField(
                    style: alnText(13),
                    decoration: alnInputDecoration(label: 'Digite "${preview.requireText}"'),
                    onChanged: (v) => setState(() => typed = v),
                  ),
                ],
              ],
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
            if (blocked == null)
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
                onPressed: ready ? () => Navigator.pop(context, typed) : null,
                child: const Text('Excluir'),
              ),
          ],
        );
      },
    ),
  );
}

typedef ImobDbTenantForm = ({
  String name,
  String slug,
  String email,
  String password,
  String whatsapp,
  String city,
  double monthlyFee,
});

/// Dados do cadastro de cliente (o mesmo do TRI: cria o cliente e o login).
Future<ImobDbTenantForm?> showImobDbTenantForm(BuildContext context) {
  final values = <String, String>{};
  String get(String k) => (values[k] ?? '').trim();
  return showDialog<ImobDbTenantForm>(
    context: context,
    barrierDismissible: false,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        final slug = clienteSlugify(get('slug').isEmpty ? get('name') : get('slug'));
        final ready = get('name').isNotEmpty && slug.length >= 3 && get('email').contains('@') && get('password').length >= 6;
        Widget field(String key, String label, {bool secret = false}) => Padding(
              padding: const EdgeInsets.only(top: 10),
              child: TextField(
                style: alnText(13),
                obscureText: secret,
                decoration: alnInputDecoration(label: label),
                onChanged: (v) => setState(() => values[key] = v),
              ),
            );
        return AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text('Novo cliente', style: alnText(16, weight: FontWeight.w800)),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                field('name', 'Nome *'),
                field('slug', 'Slug do site (opcional)'),
                if (slug.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('Site: /imoveis/$slug', style: alnText(12, color: kAlnTextSec)),
                  ),
                field('email', 'E-mail do login *'),
                field('password', 'Senha (mín. 6) *', secret: true),
                field('whatsapp', 'WhatsApp'),
                field('city', 'Cidade'),
                field('monthlyFee', 'Mensalidade (R\$)'),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
            FilledButton(
              onPressed: !ready
                  ? null
                  : () => Navigator.pop(context, (
                        name: get('name'),
                        slug: slug,
                        email: get('email').toLowerCase(),
                        password: values['password']!,
                        whatsapp: get('whatsapp'),
                        city: get('city'),
                        monthlyFee: double.tryParse(get('monthlyFee').replaceAll('.', '').replaceAll(',', '.')) ?? 0,
                      )),
              child: const Text('Criar cliente'),
            ),
          ],
        );
      },
    ),
  );
}
