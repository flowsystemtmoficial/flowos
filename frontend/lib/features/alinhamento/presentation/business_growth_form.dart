import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/business.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart' show alnInputDecoration;
import 'business_widgets.dart';

class GrowthField {
  final String keyName, label;
  final bool required, number, decimal, date;
  final int lines;
  final Map<String, String>? choices;
  const GrowthField(
    this.keyName,
    this.label, {
    this.required = false,
    this.number = false,
    this.decimal = false,
    this.date = false,
    this.lines = 1,
    this.choices,
  });
}

class BizGrowthForm extends ConsumerStatefulWidget {
  final String title, action, description;
  final List<GrowthField> fields;
  final Map<String, dynamic> initial;
  final Map<String, dynamic> Function(Map<String, dynamic>)? transform;
  const BizGrowthForm({
    super.key,
    required this.title,
    required this.action,
    required this.fields,
    this.initial = const {},
    this.description = '',
    this.transform,
  });
  @override
  ConsumerState<BizGrowthForm> createState() => _BizGrowthFormState();
}

class _BizGrowthFormState extends ConsumerState<BizGrowthForm> {
  final form = GlobalKey<FormState>();
  late final controllers = {
    for (final field in widget.fields)
      field.keyName: TextEditingController(
        text:
            widget.initial[field.keyName]?.toString() ??
            (field.choices?.keys.first ?? ''),
      ),
  };
  bool saving = false;
  @override
  void dispose() {
    for (final c in controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  double? numeric(String value) {
    var input = value.trim();
    if (input.contains(',')) {
      input = input.replaceAll('.', '').replaceAll(',', '.');
    }
    return double.tryParse(input);
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    setState(() => saving = true);
    try {
      final values = {
        ...widget.initial,
        for (final field in widget.fields)
          field.keyName: field.number || field.decimal
              ? (controllers[field.keyName]!.text.trim().isEmpty
                    ? null
                    : numeric(controllers[field.keyName]!.text))
              : controllers[field.keyName]!.text.trim(),
      };
      final result = await ref
          .read(businessRepositoryProvider)
          .growthAction(
            widget.action,
            widget.transform?.call(values) ?? values,
          );
      ref.invalidate(businessProvider);
      if (mounted) Navigator.pop(context, result);
    } catch (error) {
      if (mounted) {
        setState(() => saving = false);
        avisoBiz(context, error);
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: kAlnSurfaceAlt,
    title: Text(widget.title, style: alnText(18, weight: FontWeight.w800)),
    content: SizedBox(
      width: 620,
      child: SingleChildScrollView(
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.description.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    widget.description,
                    style: alnText(13, color: kAlnTextSec),
                  ),
                ),
              for (final field in widget.fields)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: field.choices != null
                      ? DropdownButtonFormField<String>(
                          initialValue:
                              field.choices!.containsKey(
                                controllers[field.keyName]!.text,
                              )
                              ? controllers[field.keyName]!.text
                              : field.choices!.keys.first,
                          isExpanded: true,
                          dropdownColor: kAlnSurfaceAlt,
                          style: alnText(13),
                          decoration: alnInputDecoration(label: field.label),
                          items: [
                            for (final entry in field.choices!.entries)
                              DropdownMenuItem(
                                value: entry.key,
                                child: Text(
                                  entry.value,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: saving
                              ? null
                              : (value) => setState(
                                  () => controllers[field.keyName]!.text =
                                      value ?? '',
                                ),
                        )
                      : TextFormField(
                          controller: controllers[field.keyName],
                          maxLines: field.lines,
                          maxLength: field.lines > 1 ? 4000 : 160,
                          style: alnText(13),
                          keyboardType: field.number || field.decimal
                              ? const TextInputType.numberWithOptions(
                                  decimal: true,
                                  signed: true,
                                )
                              : null,
                          decoration: alnInputDecoration(
                            label: field.label,
                          ).copyWith(counterText: ''),
                          validator: (value) {
                            final text = (value ?? '').trim();
                            if (field.required && text.isEmpty) {
                              return 'Preencha este campo.';
                            }
                            if (text.isEmpty) return null;
                            if ((field.number || field.decimal) &&
                                (numeric(text) == null ||
                                    !numeric(text)!.isFinite)) {
                              return 'Informe um número válido.';
                            }
                            if (field.date &&
                                (!RegExp(
                                      r'^\d{4}-\d{2}-\d{2}$',
                                    ).hasMatch(text) ||
                                    DateTime.tryParse(
                                          text,
                                        )?.toIso8601String().substring(0, 10) !=
                                        text)) {
                              return 'Use uma data válida: AAAA-MM-DD.';
                            }
                            return null;
                          },
                        ),
                ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: saving ? null : () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: saving ? null : save,
        child: Text(saving ? 'Salvando…' : 'Salvar'),
      ),
    ],
  );
}
