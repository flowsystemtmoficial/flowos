import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';

import '../../dashboard/presentation/flowos_mindmap_export.dart' show saveMindMapExport, utf8Bytes;
import '../data/imob_screen_export.dart';
import 'services/imob_playbook_pdf.dart';

/// Gera a exportação escolhida (`pdf`, `md`, `json` ou `copy`) e devolve o aviso para mostrar
/// (null no PDF, que já abre o compartilhamento).
Future<String?> exportImobDocument(
  String kind, {
  required String markdown,
  required String Function() json,
  required String Function(String ext) fileName,
  required String title,
  required String copiedMessage,
}) async {
  switch (kind) {
    case 'copy':
      await Clipboard.setData(ClipboardData(text: markdown));
      return copiedMessage;
    case 'pdf':
      final bytes = await buildImobPlaybookPdf(markdown, title: title);
      await Printing.sharePdf(bytes: bytes, filename: fileName('pdf'));
      return null;
    default:
      final isJson = kind == 'json';
      final name = fileName(kind);
      final dest = await saveMindMapExport(
        bytes: utf8Bytes(isJson ? json() : markdown),
        fileName: name,
        mimeType: isJson ? 'application/json' : 'text/markdown',
      );
      return dest == null || dest.isEmpty ? 'Arquivo $name pronto.' : 'Salvo: $dest';
  }
}

/// Botão "Exportar" com o menu de formatos. [onExport] nulo desabilita (nada para exportar).
class ImobExportButton extends StatelessWidget {
  final void Function(String kind)? onExport;
  final bool busy;
  final String emptyTooltip;
  /// Altura igual à dos botões padrão (os heros usam o botão maior).
  final bool compact;
  final String label;
  /// Falso em documentos que não voltam pela importação.
  final bool json;
  const ImobExportButton(
      {super.key,
      required this.onExport,
      required this.emptyTooltip,
      this.busy = false,
      this.compact = false,
      this.label = 'Exportar',
      this.json = true});

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        enabled: !busy && onExport != null,
        tooltip: onExport == null ? emptyTooltip : 'Exportar',
        onSelected: onExport,
        itemBuilder: (_) => [
          const PopupMenuItem(value: 'pdf', child: Text('PDF')),
          const PopupMenuItem(value: 'md', child: Text('Markdown (.md)')),
          if (json) const PopupMenuItem(value: 'json', child: Text('JSON (reimportável)')),
          const PopupMenuItem(value: 'copy', child: Text('Copiar texto')),
        ],
        child: IgnorePointer(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white70,
              side: const BorderSide(color: Colors.white24),
              padding: compact ? null : const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            ),
            onPressed: onExport == null || busy ? null : () {},
            icon: const Icon(Icons.ios_share_rounded, size: 18),
            label: Text(label),
          ),
        ),
      );
}

/// "Exportar" de uma tela: recebe o documento pronto ([doc]) ou como carregá-lo ([load]) e cuida do resto.
/// Sem os dois, fica desabilitado.
class ImobDocExportButton extends StatefulWidget {
  final ImobExportDoc? doc;
  final Future<ImobExportDoc?> Function()? load;
  final bool compact;
  final String label;
  const ImobDocExportButton({super.key, this.doc, this.load, this.compact = false, this.label = 'Exportar'});

  @override
  State<ImobDocExportButton> createState() => _ImobDocExportState();
}

class _ImobDocExportState extends State<ImobDocExportButton> {
  bool _busy = false;

  Future<void> _export(String kind) async {
    final messenger = ScaffoldMessenger.of(context);
    void snack(String msg, {bool error = false}) => messenger.showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: error ? const Color(0xFFB91C1C) : const Color(0xFF065F46)));
    setState(() => _busy = true);
    try {
      final doc = widget.doc ?? await widget.load!();
      if (doc == null) {
        snack('Nada preenchido para exportar.');
        return;
      }
      final now = DateTime.now();
      final msg = await exportImobDocument(
        kind,
        markdown: doc.markdown,
        json: () => doc.json,
        fileName: (ext) => doc.fileName(now, ext),
        title: doc.title,
        copiedMessage: 'Texto copiado.',
      );
      if (msg != null) snack(msg);
    } catch (e) {
      snack('Falha ao exportar: ${'$e'.replaceFirst('Exception: ', '')}', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ImobExportButton(
        onExport: widget.doc == null && widget.load == null ? null : _export,
        busy: _busy,
        compact: widget.compact,
        label: widget.label,
        json: widget.doc?.json != '',
        emptyTooltip: 'Nada preenchido para exportar',
      );
}
