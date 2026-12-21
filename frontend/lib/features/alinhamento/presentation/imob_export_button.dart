import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';

import '../../dashboard/presentation/flowos_mindmap_export.dart' show saveMindMapExport, utf8Bytes;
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
  const ImobExportButton({super.key, required this.onExport, required this.emptyTooltip, this.busy = false});

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        enabled: !busy && onExport != null,
        tooltip: onExport == null ? emptyTooltip : 'Exportar',
        onSelected: onExport,
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'pdf', child: Text('PDF')),
          PopupMenuItem(value: 'md', child: Text('Markdown (.md)')),
          PopupMenuItem(value: 'json', child: Text('JSON (reimportável)')),
          PopupMenuItem(value: 'copy', child: Text('Copiar texto')),
        ],
        child: IgnorePointer(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white70,
              side: const BorderSide(color: Colors.white24),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            ),
            onPressed: onExport == null || busy ? null : () {},
            icon: const Icon(Icons.ios_share_rounded, size: 18),
            label: const Text('Exportar'),
          ),
        ),
      );
}
