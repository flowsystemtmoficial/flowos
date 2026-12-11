import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'connection_panel.dart';

class ConversationAttachment extends StatefulWidget {
  const ConversationAttachment({
    super.key,
    required this.messageId,
    required this.call,
  });
  final String messageId;
  final CommunicationsCall call;
  @override
  State<ConversationAttachment> createState() => _ConversationAttachmentState();
}

class _ConversationAttachmentState extends State<ConversationAttachment> {
  bool _busy = false;
  Future<void> _open() async {
    setState(() => _busy = true);
    try {
      final data = await widget.call('query', 'communications:getAttachment', {
        'messageId': widget.messageId,
      });
      final bytes = base64Decode(data['base64'] as String);
      if (!mounted) return;
      if ((data['mime'] as String).startsWith('image/')) {
        await showDialog<void>(
          context: context,
          builder: (context) => Dialog(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: InteractiveViewer(
                    child: Image.memory(bytes, fit: BoxFit.contain),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Fechar'),
                ),
              ],
            ),
          ),
        );
      } else {
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile.fromData(
                bytes,
                mimeType: data['mime'],
                name: data['filename'],
              ),
            ],
            fileNameOverrides: [data['filename']],
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível abrir o arquivo: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: _busy ? null : _open,
    icon: const Icon(Icons.attachment),
    label: Text(_busy ? 'Abrindo…' : 'Abrir imagem / PDF'),
  );
}
