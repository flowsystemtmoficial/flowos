import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/grillflow/presentation/grill_theme.dart';

/// Chamados do restaurante. São respondidos no painel do ChefGrowth.
final grillTicketsProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final res = await ref.watch(convexClientProvider).query('grill:listMyTickets', <String, dynamic>{});
  return [for (final t in res as List) Map<String, dynamic>.from(t as Map)];
});

const _statusLabels = {'open': 'Aguardando resposta', 'answered': 'Respondido', 'closed': 'Encerrado'};
const _statusColors = {'open': Color(0xFFF59E0B), 'answered': Color(0xFF10B981), 'closed': Color(0xFF94A3B8)};

class GrillSupportTickets extends ConsumerWidget {
  const GrillSupportTickets({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tickets = ref.watch(grillTicketsProvider);
    final primary = grillPrimary(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: primary, padding: const EdgeInsets.symmetric(vertical: 14)),
          onPressed: () async {
            final sent = await showDialog<bool>(context: context, builder: (_) => const _NewTicketDialog());
            if (sent == true) ref.invalidate(grillTicketsProvider);
          },
          icon: const Icon(Icons.add_comment_rounded),
          label: const Text('Abrir chamado'),
        ),
        ...tickets.when(
          loading: () => const [Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))],
          error: (_, __) => [
            TextButton(
              onPressed: () => ref.invalidate(grillTicketsProvider),
              child: const Text('Não foi possível carregar seus chamados. Tentar de novo.'),
            ),
          ],
          data: (list) => [for (final t in list) _TicketCard(t)],
        ),
      ],
    );
  }
}

class _TicketCard extends StatelessWidget {
  final Map<String, dynamic> ticket;

  const _TicketCard(this.ticket);

  @override
  Widget build(BuildContext context) {
    final status = '${ticket['status'] ?? 'open'}';
    final reply = '${ticket['adminReply'] ?? ''}';
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF16161C).withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${ticket['subject'] ?? ''}', style: GoogleFonts.inter(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            _statusLabels[status] ?? status,
            style: GoogleFonts.inter(color: _statusColors[status] ?? Colors.white54, fontSize: 11, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text('${ticket['message'] ?? ''}', style: GoogleFonts.inter(color: Colors.white60, fontSize: 13, height: 1.5)),
          if (reply.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Resposta do suporte', style: GoogleFonts.inter(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(reply, style: GoogleFonts.inter(color: Colors.white, fontSize: 13, height: 1.5)),
          ],
        ],
      ),
    );
  }
}

class _NewTicketDialog extends ConsumerStatefulWidget {
  const _NewTicketDialog();

  @override
  ConsumerState<_NewTicketDialog> createState() => _NewTicketDialogState();
}

class _NewTicketDialogState extends ConsumerState<_NewTicketDialog> {
  final _subject = TextEditingController();
  final _message = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_subject.text.trim().length < 3 || _message.text.trim().length < 5) {
      setState(() => _error = 'Preencha o assunto e conte o que está acontecendo.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref.read(convexClientProvider).mutation('grill:createTicket', {
        'subject': _subject.text.trim(),
        'message': _message.text.trim(),
      });
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = '$e'.replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Abrir chamado'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: _subject, maxLength: 140, decoration: const InputDecoration(labelText: 'Assunto')),
            TextField(controller: _message, maxLength: 4000, minLines: 3, maxLines: 8, decoration: const InputDecoration(labelText: 'O que aconteceu?')),
            if (_error != null) Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _sending ? null : () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
        FilledButton(onPressed: _sending ? null : _send, child: Text(_sending ? 'Enviando…' : 'Enviar')),
      ],
    );
  }
}
