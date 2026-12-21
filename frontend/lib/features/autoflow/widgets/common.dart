import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/autoflow_providers.dart';
import '../data/models.dart';

/// Tira a mensagem do servidor de dentro do "Erro HTTP: 400 - {...}".
String errorMessage(Object error) {
  final text = error.toString().replaceFirst('Exception: ', '');
  final start = text.indexOf('{');
  if (start >= 0) {
    try {
      final body = jsonDecode(text.substring(start)) as Map;
      final message = body['errorMessage'] ?? body['error'] ?? body['message'];
      if (message != null) return message.toString();
    } catch (_) {}
  }
  return text;
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

/// Executa uma gravação mostrando o erro (e a confirmação, se houver).
Future<bool> guard(BuildContext context, Future<void> Function() work, {String? success}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await work();
    if (success != null) messenger.showSnackBar(SnackBar(content: Text(success)));
    return true;
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(errorMessage(e))));
    return false;
  }
}

Future<bool> confirm(BuildContext context, String title, {String? message, String action = 'Excluir'}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: message == null ? null : Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(action)),
      ],
    ),
  );
  return result == true;
}

const _mimeTypes = {'png': 'image/png', 'jpg': 'image/jpeg', 'jpeg': 'image/jpeg', 'webp': 'image/webp', 'pdf': 'application/pdf'};

/// Escolhe uma imagem (ou PDF), envia e devolve o storageId.
Future<String?> pickAndUpload(BuildContext context, WidgetRef ref, {bool allowPdf = false}) async {
  final file = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: ['png', 'jpg', 'jpeg', 'webp', if (allowPdf) 'pdf'],
  );
  if (file == null) return null;
  String? storageId;
  if (!context.mounted) return null;
  await guard(context, () async {
    final bytes = await file.readAsBytes();
    final mime = _mimeTypes[(file.extension ?? '').toLowerCase()] ?? 'image/jpeg';
    storageId = await ref.read(autoflowApiProvider).upload(bytes, mime);
  });
  return storageId;
}

/// Carregando, erro com "tentar de novo" ou conteúdo.
class AsyncView<T> extends ConsumerWidget {
  const AsyncView(this.value, {super.key, required this.builder});
  final AsyncValue<T> value;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return value.when(
      skipLoadingOnReload: true,
      data: builder,
      loading: () => const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(errorMessage(e), textAlign: TextAlign.center),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => ref.read(autoflowApiProvider).refresh(),
                child: const Text('Tentar de novo'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(padding: const EdgeInsets.all(24), child: Text(message, textAlign: TextAlign.center)),
      );
}

/// Conteúdo centralizado e com largura máxima no desktop.
class PageList extends StatelessWidget {
  const PageList({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final side = constraints.maxWidth > 960 ? (constraints.maxWidth - 960) / 2 : 0.0;
          return ListView(padding: EdgeInsets.fromLTRB(16 + side, 16, 16 + side, 88), children: children);
        },
      );
}

class SectionCard extends StatelessWidget {
  const SectionCard({super.key, this.title, this.action, required this.children});
  final String? title;
  final Widget? action;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (title != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(child: Text(title!, style: Theme.of(context).textTheme.titleMedium)),
                      ?action,
                    ],
                  ),
                ),
              ...children,
            ],
          ),
        ),
      );
}

class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key, this.color});
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(width: 12),
            Flexible(
              child: Text(value, textAlign: TextAlign.end, style: TextStyle(fontWeight: FontWeight.w600, color: color)),
            ),
          ],
        ),
      );
}

/// Cartões de número lado a lado.
class StatGrid extends StatelessWidget {
  const StatGrid(this.stats, {super.key});
  final List<({String label, String value, String? hint})> stats;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 700 ? stats.length.clamp(1, 4) : 2;
          final width = (constraints.maxWidth - (columns - 1) * 8) / columns;
          final theme = Theme.of(context);
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final stat in stats)
                SizedBox(
                  width: width,
                  child: Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(stat.label, style: theme.textTheme.bodySmall),
                          const SizedBox(height: 4),
                          FittedBox(fit: BoxFit.scaleDown, child: Text(stat.value, style: theme.textTheme.titleLarge)),
                          if (stat.hint != null) Text(stat.hint!, style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      );
}

class MoneyField extends StatelessWidget {
  const MoneyField({super.key, required this.controller, required this.label, this.required = false, this.onChanged});
  final TextEditingController controller;
  final String label;
  final bool required;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        onChanged: onChanged,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label, prefixText: 'R\$ ', border: const OutlineInputBorder()),
        validator: (value) {
          final text = value?.trim() ?? '';
          if (text.isEmpty) return required ? 'Obrigatório' : null;
          final amount = parseMoney(text);
          return amount == null || amount < 0 ? 'Valor inválido' : null;
        },
      );
}

/// Data 'AAAA-MM-DD' escolhida no calendário.
class DateField extends StatelessWidget {
  const DateField({super.key, required this.label, required this.value, required this.onChanged, this.clearable = true});
  final String label;
  final String? value;
  final ValueChanged<String?> onChanged;
  final bool clearable;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: DateTime.tryParse(value ?? '') ?? DateTime.now(),
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
          );
          if (picked != null) onChanged(isoDate(picked));
        },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            suffixIcon: clearable && value != null
                ? IconButton(icon: const Icon(Icons.clear), onPressed: () => onChanged(null))
                : const Icon(Icons.calendar_today_outlined),
          ),
          child: Text(value == null ? '' : formatDate(value)),
        ),
      );
}

/// Foto remota com ícone de reserva.
class RemotePhoto extends StatelessWidget {
  const RemotePhoto(this.url, {super.key, required this.icon, this.width, this.height, this.radius = 8});
  final String? url;
  final IconData icon;
  final double? width;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: width,
      height: height,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Icon(icon),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: url == null
          ? fallback
          : Image.network(url!, width: width, height: height, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback),
    );
  }
}
