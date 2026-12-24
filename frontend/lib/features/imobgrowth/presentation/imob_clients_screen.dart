import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_crm_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// Abre o WhatsApp de um número brasileiro (com ou sem 55) com a mensagem pronta.
void imobOpenWhatsApp(String phone, String text) {
  final digits = phone.replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) return;
  final full = digits.startsWith('55') || digits.length > 11 ? digits : '55$digits';
  launchUrl(Uri.parse('https://wa.me/$full?text=${Uri.encodeComponent(text)}'), mode: LaunchMode.externalApplication);
}

/// Contatos montados a partir dos atendimentos (mesmo telefone = mesma pessoa).
/// Corretor recebe do servidor só os atendimentos dele.
class ImobClientsScreen extends ConsumerStatefulWidget {
  const ImobClientsScreen({super.key});

  @override
  ConsumerState<ImobClientsScreen> createState() => _ImobClientsScreenState();
}

class _ImobClientsScreenState extends ConsumerState<ImobClientsScreen> {
  String _query = '';

  List<List<ImobLead>> _clients(List<ImobLead> leads) {
    final groups = <String, List<ImobLead>>{};
    for (final l in leads) {
      if (l.isClick) continue;
      final phone = (l.phone ?? '').replaceAll(RegExp(r'\D'), '');
      final email = (l.email ?? '').toLowerCase();
      groups.putIfAbsent(phone.isNotEmpty ? phone : (email.isNotEmpty ? email : l.id), () => []).add(l);
    }
    final old = DateTime(2000);
    for (final g in groups.values) {
      g.sort((a, b) => (b.createdAt ?? old).compareTo(a.createdAt ?? old));
    }
    final q = _query.trim().toLowerCase();
    return groups.values
        .where((g) => q.isEmpty || g.any((l) => [l.name, l.phone, l.email].any((v) => v?.toLowerCase().contains(q) ?? false)))
        .toList()
      ..sort((a, b) => (b.first.createdAt ?? old).compareTo(a.first.createdAt ?? old));
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(imobLeadsProvider);
    final accent = imobAccent(ref);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: async.when(
        loading: () => Center(child: CircularProgressIndicator(color: accent)),
        error: (e, _) => Center(child: Text('Erro ao carregar clientes: $e', style: imobText(14))),
        data: (leads) {
          final clients = _clients(leads);
          return ImobCentered(
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: clients.length + 1,
              itemBuilder: (context, i) {
                if (i > 0) return _card(clients[i - 1], accent);
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  ImobHeader(eyebrow: '${clients.length} contatos', title: 'Clientes'),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: TextFormField(
                      initialValue: _query,
                      style: imobText(14),
                      decoration: imobInput(context, 'Buscar por nome, telefone ou e-mail'),
                      onChanged: (v) => setState(() => _query = v),
                    ),
                  ),
                  if (clients.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('Nenhum cliente por aqui ainda.',
                          textAlign: TextAlign.center, style: imobText(14, color: context.imob.textSec)),
                    ),
                ]);
              },
            ),
          );
        },
      ),
    );
  }

  Widget _card(List<ImobLead> history, Color accent) {
    final last = history.first;
    final name = history.map((l) => l.name).firstWhere((n) => n != null, orElse: () => null) ?? 'Sem nome';
    final phone = last.phone ?? '';
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Material(
        color: context.imob.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(context.imob.card(16)),
          side: BorderSide(color: context.imob.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          key: PageStorageKey(last.id),
          shape: const Border(),
          title: Text(name, style: imobText(14.5, weight: FontWeight.w800)),
          subtitle: Text(
            [if (phone.isNotEmpty) phone, '${history.length} atendimento${history.length == 1 ? '' : 's'}'].join(' · '),
            style: imobText(12, color: context.imob.textSec),
          ),
          leading: CircleAvatar(
            backgroundColor: accent.withValues(alpha: 0.15),
            child: Text(name.characters.first.toUpperCase(), style: imobText(14, weight: FontWeight.w800, color: accent)),
          ),
          children: [
            for (final l in history)
              ListTile(
                dense: true,
                title: Text(l.propertyTitle ?? 'Sem imóvel', style: imobText(13, weight: FontWeight.w600)),
                subtitle: Text('${ref.watch(imobFunnelProvider).label(l.status)} · ${imobDateTime(l.createdAt)}',
                    style: imobText(12, color: context.imob.textSec)),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/imobgrowth/leads/${l.id}'),
              ),
            if (phone.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: OutlinedButton.icon(
                  onPressed: () {
                    imobOpenWhatsApp(phone, 'Olá! Tudo bem?');
                    imobRegisterContact(ref, history.first.id);
                  },
                  icon: const Icon(Icons.chat_rounded, size: 18),
                  label: const Text('Chamar no WhatsApp'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
