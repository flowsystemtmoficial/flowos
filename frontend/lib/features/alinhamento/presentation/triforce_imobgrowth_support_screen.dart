import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';

const _kAccent = Color(0xFF0EA5E9);

/// Triforce › ImobGrowth › Suporte: chamados abertos pelos corretores.
class TriforceImobGrowthSupportScreen extends ConsumerStatefulWidget {
  const TriforceImobGrowthSupportScreen({super.key});

  @override
  ConsumerState<TriforceImobGrowthSupportScreen> createState() => _State();
}

class _State extends ConsumerState<TriforceImobGrowthSupportScreen> {
  String _filter = 'open'; // open | answered | closed | all

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? const Color(0xFFB91C1C) : const Color(0xFF065F46),
    ));
  }

  Future<void> _reply(ImobTicket t) async {
    final ctrl = TextEditingController(text: t.adminReply ?? '');
    final text = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Responder · ${t.subject}', style: alnText(16, weight: FontWeight.w800)),
        content: SizedBox(
          width: 440,
          child: TextField(
            controller: ctrl,
            maxLines: 6,
            autofocus: true,
            style: alnText(14),
            decoration: const InputDecoration(hintText: 'Escreva a resposta para o corretor'),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, ctrl.text.trim()), child: const Text('Enviar resposta')),
        ],
      ),
    );
    ctrl.dispose();
    if (text == null || text.isEmpty) return;
    try {
      await ref.read(imobGrowthRepositoryProvider).adminReplyTicket(t.id, reply: text);
      ref.invalidate(imobAdminTicketsProvider);
      _snack('Resposta enviada.');
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''), error: true);
    }
  }

  Future<void> _setStatus(ImobTicket t, String status) async {
    try {
      await ref.read(imobGrowthRepositoryProvider).adminReplyTicket(t.id, status: status);
      ref.invalidate(imobAdminTicketsProvider);
    } catch (e) {
      _snack('$e'.replaceFirst('Exception: ', ''), error: true);
    }
  }

  Future<void> _whatsapp(ImobTicket t) async {
    final digits = (t.tenantWhatsapp ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return;
    final phone = digits.length <= 11 ? '55$digits' : digits;
    await launchUrl(Uri.parse('https://wa.me/$phone'), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(imobAdminTicketsProvider);
    const colors = {'open': Color(0xFFF59E0B), 'answered': Color(0xFF10B981), 'closed': kAlnTextSec};
    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          const Icon(Icons.support_agent_rounded, color: _kAccent),
          const SizedBox(width: 10),
          Flexible(child: Text('ImobGrowth · Suporte', style: alnText(18, weight: FontWeight.w800))),
        ]),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Erro ao carregar chamados: $e', style: alnText(13, color: Colors.redAccent)),
          ),
        ),
        data: (all) {
          final list = _filter == 'all' ? all : all.where((t) => t.status == _filter).toList();
          int count(String s) => all.where((t) => t.status == s).length;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
            children: [
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final f in [
                  ('open', 'Abertos (${count('open')})'),
                  ('answered', 'Respondidos'),
                  ('closed', 'Encerrados'),
                  ('all', 'Todos'),
                ])
                  ChoiceChip(
                    label: Text(f.$2),
                    selected: _filter == f.$1,
                    onSelected: (_) => setState(() => _filter = f.$1),
                  ),
              ]),
              const SizedBox(height: 12),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(40),
                  child: Center(child: Text('Nenhum chamado aqui.', style: alnText(13, color: kAlnTextSec))),
                ),
              for (final t in list)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: kAlnSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: kAlnBorder),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(t.subject, style: alnText(14.5, weight: FontWeight.w800))),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: (colors[t.status] ?? kAlnTextSec).withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(kImobTicketStatuses[t.status] ?? t.status,
                            style: alnText(11, weight: FontWeight.w800, color: colors[t.status] ?? kAlnTextSec)),
                      ),
                    ]),
                    const SizedBox(height: 2),
                    Text(
                      '${t.tenantName ?? 'Cliente'}${t.createdAt == null ? '' : ' · ${_fmt(t.createdAt!)}'}',
                      style: alnText(12, color: kAlnTextSec),
                    ),
                    const SizedBox(height: 8),
                    Text(t.message, style: alnText(13.5)),
                    if (t.adminReply != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text('Você: ${t.adminReply}', style: alnText(13)),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 6, children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: _kAccent),
                        onPressed: () => _reply(t),
                        icon: const Icon(Icons.reply_rounded, size: 18),
                        label: Text(t.adminReply == null ? 'Responder' : 'Editar resposta'),
                      ),
                      if ((t.tenantWhatsapp ?? '').isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: () => _whatsapp(t),
                          icon: const Icon(Icons.chat_rounded, size: 18),
                          label: const Text('WhatsApp do cliente'),
                        ),
                      if (t.status != 'closed')
                        TextButton(onPressed: () => _setStatus(t, 'closed'), child: const Text('Encerrar'))
                      else
                        TextButton(onPressed: () => _setStatus(t, 'open'), child: const Text('Reabrir')),
                    ]),
                  ]),
                ),
            ],
          );
        },
      ),
    );
  }
}

String _fmt(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} '
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
