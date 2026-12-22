import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/regiao.dart';
import 'alinhamento_theme.dart';

const kImobAiColor = Color(0xFFA78BFA);
const _kGood = Color(0xFF34D399);
const _kImobAccent = Color(0xFF0EA5E9);

/// Mostra um prompt pronto para copiar e colar numa IA externa. Com [onImport], a própria janela
/// traz "Importar resposta", que fecha o prompt e chama a importação.
Future<void> showImobPrompt(
  BuildContext context, {
  required String title,
  required String prompt,
  VoidCallback? onImport,
}) async {
  final completo = await comRegiao(context, prompt);
  if (!context.mounted) return;
  final wantsImport = await showDialog<bool>(
    context: context,
    builder: (_) => ImobPromptDialog(title: title, prompt: completo, canImport: onImport != null),
  );
  if (wantsImport == true && context.mounted) onImport?.call();
}

/// Abre o diálogo de importação e devolve `(resultado, substituir)` ou null.
Future<(T, bool)?> showImobImport<T>(
  BuildContext context, {
  required String title,
  required T Function(String text) parse,
  required Map<String, int> Function(T value) counts,
  bool allowReplace = true,
  bool initialReplace = false,
}) =>
    showDialog<(T, bool)>(
      context: context,
      builder: (_) => ImobImportDialog<T>(
        title: title,
        parse: parse,
        counts: counts,
        allowReplace: allowReplace,
        initialReplace: initialReplace,
      ),
    );

/// Botão "Gerar prompt de IA" (a importação fica dentro da janela do prompt), com [trailing] ao lado.
class ImobAiButtons extends StatelessWidget {
  final VoidCallback onPrompt;
  final Widget? trailing;
  const ImobAiButtons({super.key, required this.onPrompt, this.trailing});

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: kImobAiColor, foregroundColor: Colors.black),
          onPressed: onPrompt,
          icon: const Icon(Icons.auto_awesome_rounded, size: 18),
          label: const Text('Gerar prompt de IA'),
        ),
        if (trailing != null) trailing!,
      ]);
}

class ImobPromptDialog extends StatelessWidget {
  final String title;
  final String prompt;
  final bool canImport;
  const ImobPromptDialog({super.key, required this.title, required this.prompt, this.canImport = false});

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Row(children: [
          const Icon(Icons.auto_awesome_rounded, color: kImobAiColor),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: alnText(16, weight: FontWeight.w800))),
        ]),
        content: SizedBox(
          width: 760,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(
              '1. Copie e cole numa IA (de preferência com busca na web).  2. Copie a resposta em JSON.  '
              '3. Volte aqui e use "Importar resposta".',
              style: alnText(12.5, color: kAlnTextSec),
            ),
            const SizedBox(height: 10),
            Flexible(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF0B0D13),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: kAlnBorder),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(prompt, style: const TextStyle(fontFamily: 'monospace', fontSize: 12, height: 1.4)),
                ),
              ),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar')),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: kImobAiColor, foregroundColor: Colors.black),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: prompt));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Prompt copiado.')));
              }
            },
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Copiar prompt'),
          ),
          if (canImport)
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: _kImobAccent),
              onPressed: () => Navigator.pop(context, true),
              icon: const Icon(Icons.download_rounded, size: 16),
              label: const Text('Importar resposta'),
            ),
        ],
      );
}

class ImobImportDialog<T> extends StatefulWidget {
  final String title;
  final T Function(String text) parse;
  final Map<String, int> Function(T value) counts;
  final bool allowReplace;
  final bool initialReplace;
  const ImobImportDialog({
    super.key,
    required this.title,
    required this.parse,
    required this.counts,
    this.allowReplace = true,
    this.initialReplace = false,
  });

  @override
  State<ImobImportDialog<T>> createState() => _ImobImportDialogState<T>();
}

class _ImobImportDialogState<T> extends State<ImobImportDialog<T>> {
  final _text = TextEditingController();
  T? _parsed;
  String? _error;
  late bool _replace = widget.allowReplace && widget.initialReplace;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _analyze() {
    try {
      final value = widget.parse(_text.text);
      setState(() {
        _parsed = value;
        _error = null;
      });
    } on FormatException catch (e) {
      setState(() {
        _parsed = null;
        _error = e.message;
      });
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text == null) return;
    _text.text = data!.text!;
    _analyze();
  }

  Widget _chip(String text, bool ok) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: (ok ? _kGood : kAlnTextSec).withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(ok ? Icons.check_rounded : Icons.remove_rounded, size: 12, color: ok ? _kGood : kAlnTextSec),
          const SizedBox(width: 4),
          Text(text, style: alnText(10.5, weight: FontWeight.w700, color: ok ? _kGood : kAlnTextSec)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final parsed = _parsed;
    return AlertDialog(
      backgroundColor: kAlnSurface,
      title: Text(widget.title, style: alnText(16, weight: FontWeight.w800)),
      content: SizedBox(
        width: 720,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Cole a resposta da IA. Pode vir com texto em volta ou dentro de ```json.',
                style: alnText(12.5, color: kAlnTextSec)),
            const SizedBox(height: 8),
            TextField(
              controller: _text,
              minLines: 8,
              maxLines: 14,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              decoration: const InputDecoration(hintText: '{ ... }'),
              onChanged: (_) {
                if (_parsed != null || _error != null) {
                  setState(() {
                    _parsed = null;
                    _error = null;
                  });
                }
              },
            ),
            const SizedBox(height: 8),
            Row(children: [
              TextButton.icon(
                onPressed: _paste,
                icon: const Icon(Icons.content_paste_rounded, size: 16),
                label: const Text('Colar da área de transferência'),
              ),
              const Spacer(),
              OutlinedButton(onPressed: _analyze, child: const Text('Analisar')),
            ]),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!, style: alnText(12.5, color: Colors.redAccent)),
              ),
            if (parsed != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _kGood.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _kGood.withValues(alpha: 0.4)),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Prévia da importação', style: alnText(13, weight: FontWeight.w800, color: _kGood)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    for (final e in widget.counts(parsed).entries) _chip('${e.key}: ${e.value}', e.value > 0),
                  ]),
                ]),
              ),
              if (widget.allowReplace) ...[
                const SizedBox(height: 10),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Mesclar'), icon: Icon(Icons.merge_rounded)),
                    ButtonSegment(value: true, label: Text('Substituir'), icon: Icon(Icons.swap_vert_rounded)),
                  ],
                  selected: {_replace},
                  onSelectionChanged: (s) => setState(() => _replace = s.first),
                ),
                const SizedBox(height: 4),
                Text(
                  _replace
                      ? 'O que vier preenchido na importação substitui o que já existe.'
                      : 'Só preenche o que está vazio e acrescenta o que é novo.',
                  style: alnText(11.5, color: kAlnTextSec),
                ),
              ],
            ],
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _kImobAccent),
          onPressed: parsed == null ? null : () => Navigator.pop(context, (parsed, _replace)),
          child: const Text('Importar'),
        ),
      ],
    );
  }
}

/// Diálogo genérico de edição: uma lista de campos (rótulo, valor, multilinha).
/// Devolve os valores na mesma ordem, ou null se cancelar.
Future<List<String>?> showImobFieldsDialog(
  BuildContext context, {
  required String title,
  required List<(String, String, bool)> fields,
}) =>
    showDialog<List<String>>(context: context, builder: (_) => _ImobFieldsDialog(title: title, fields: fields));

/// Quebra um texto em linhas não vazias.
List<String> imobLines(String text) => text.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

/// Quebra cada linha em colunas separadas por "|".
List<List<String>> imobRows(String text) => [
      for (final line in imobLines(text)) line.split('|').map((c) => c.trim()).toList(),
    ];

String imobCell(List<String> row, int i) => i < row.length ? row[i] : '';

class _ImobFieldsDialog extends StatefulWidget {
  final String title;
  final List<(String, String, bool)> fields;
  const _ImobFieldsDialog({required this.title, required this.fields});

  @override
  State<_ImobFieldsDialog> createState() => _ImobFieldsDialogState();
}

class _ImobFieldsDialogState extends State<_ImobFieldsDialog> {
  late final _ctrls = [for (final f in widget.fields) TextEditingController(text: f.$2)];

  @override
  void dispose() {
    for (final c in _ctrls) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text(widget.title, style: alnText(16, weight: FontWeight.w800)),
        content: SizedBox(
          width: 680,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < widget.fields.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextField(
                    controller: _ctrls[i],
                    minLines: widget.fields[i].$3 ? 2 : 1,
                    maxLines: widget.fields[i].$3 ? 8 : 1,
                    decoration: InputDecoration(labelText: widget.fields[i].$1, alignLabelWithHint: true),
                  ),
                ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _kImobAccent),
            onPressed: () => Navigator.pop(context, [for (final c in _ctrls) c.text.trim()]),
            child: const Text('Salvar'),
          ),
        ],
      );
}
