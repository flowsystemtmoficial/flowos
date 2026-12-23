import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/features/imobgrowth/data/imob_whatsapp.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_crm_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// Conversa do WhatsApp dentro da ficha do lead. Some quando o número não está conectado.
class ImobChatSection extends ConsumerStatefulWidget {
  final String leadId;
  const ImobChatSection({super.key, required this.leadId});

  @override
  ConsumerState<ImobChatSection> createState() => _ImobChatState();
}

class _ImobChatState extends ConsumerState<ImobChatSection> {
  final _text = TextEditingController();
  Timer? _timer;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (ref.read(imobChatProvider(widget.leadId)).valueOrNull?.connected ?? false) {
        ref.invalidate(imobChatProvider(widget.leadId));
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await ref.read(imobWhatsappRepositoryProvider).send(widget.leadId, body);
      if (!mounted) return;
      _text.clear();
      ref.invalidate(imobChatProvider(widget.leadId));
    } catch (e) {
      if (mounted) imobSnack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(imobChatProvider(widget.leadId)).valueOrNull;
    if (chat == null || !chat.connected) return const SizedBox.shrink();
    final accent = imobAccent(ref);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text('WhatsApp', style: imobText(14, weight: FontWeight.w900)),
      ),
      if (chat.messages.isNotEmpty)
        Container(
          constraints: const BoxConstraints(maxHeight: 360),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: context.imob.surface,
            borderRadius: BorderRadius.circular(context.imob.card(16)),
            border: Border.all(color: context.imob.border),
          ),
          // Invertida para abrir já na mensagem mais nova.
          child: ListView(
            reverse: true,
            shrinkWrap: true,
            children: [
              for (final m in chat.messages.reversed)
                Align(
                  alignment: m.fromMe ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 300),
                    margin: const EdgeInsets.symmetric(vertical: 3),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: m.fromMe ? accent.withValues(alpha: 0.22) : context.imob.surfaceAlt,
                      borderRadius: BorderRadius.circular(context.imob.card(14)),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(m.text, style: imobText(13)),
                      Text(
                        [
                          imobDateTime(m.at),
                          if (m.status == 'queued' || m.status == 'sending') 'enviando',
                          if (m.status == 'failed') 'falhou',
                          if (m.status == 'uncertain') 'confira no celular',
                        ].join(' · '),
                        style: imobText(10, color: context.imob.textSec),
                      ),
                    ]),
                  ),
                ),
            ],
          ),
        ),
      const SizedBox(height: 8),
      if (chat.blocked != null)
        Text(chat.blocked!, style: imobText(12, color: context.imob.textSec))
      else
        Row(children: [
          Expanded(
            child: TextField(
              controller: _text,
              style: imobText(14),
              minLines: 1,
              maxLines: 4,
              decoration: imobInput(context, 'Responder'),
            ),
          ),
          IconButton(onPressed: _sending ? null : _send, icon: Icon(Icons.send_rounded, color: accent)),
        ]),
    ]);
  }
}
