import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/autoflow_providers.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';

class AdminsTab extends ConsumerWidget {
  const AdminsTab({super.key});

  Future<void> _copy(BuildContext context, String token) async {
    await Clipboard.setData(ClipboardData(text: token));
    if (context.mounted) showMessage(context, 'Convite enviado por e-mail. Código copiado.');
  }

  Future<void> _invite(BuildContext context, WidgetRef ref) async {
    final email = TextEditingController();
    final send = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Convidar admin'),
        content: TextField(
          controller: email,
          autofocus: true,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'E-mail'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Enviar convite')),
        ],
      ),
    );
    if (send != true || !context.mounted) return;
    await guard(context, () async {
      final res = asJson(await ref.read(autoflowApiProvider).run('autoflow:inviteAdmin', {'email': email.text.trim()}));
      if (context.mounted) await _copy(context, res['token'] as String);
    });
  }

  Future<void> _promote(BuildContext context, WidgetRef ref, List<Json> candidates) async {
    final userId = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Promover existente'),
        children: [
          if (candidates.isEmpty) const EmptyState('Nenhum funcionário para promover.'),
          for (final user in candidates)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, user['_id'] as String),
              child: Text('${user['name']} · ${user['email']}'),
            ),
        ],
      ),
    );
    if (userId == null || !context.mounted) return;
    await guard(context, () => ref.read(autoflowApiProvider).run('autoflow:promoteAdmin', {'userId': userId}),
        success: 'Administrador adicionado.');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final api = ref.read(autoflowApiProvider);
    return AsyncView(
      ref.watch(adminsProvider),
      builder: (data) {
        final admins = asJsonList(data['admins']);
        final invitations = asJsonList(data['invitations']);
        return PageList(
          children: [
            Wrap(
              spacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: () => _invite(context, ref),
                  icon: const Icon(Icons.person_add_alt),
                  label: const Text('Convidar admin'),
                ),
                OutlinedButton(
                  onPressed: () => _promote(context, ref, asJsonList(data['promotable'])),
                  child: const Text('Promover existente'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SectionCard(
              title: 'Administradores ativos',
              children: [
                for (final admin in admins)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(admin['name'] as String? ?? ''),
                    subtitle: Text(admin['email'] as String? ?? ''),
                    trailing: IconButton(
                      tooltip: 'Remover acesso admin',
                      icon: const Icon(Icons.person_remove_outlined),
                      onPressed: () async {
                        if (!await confirm(context, 'Remover acesso de ${admin['name']}?', action: 'Remover')) return;
                        if (!context.mounted) return;
                        await guard(context, () => api.run('autoflow:removeAdmin', {'userId': admin['_id']}));
                      },
                    ),
                  ),
              ],
            ),
            SectionCard(
              title: 'Convites pendentes',
              children: [
                if (invitations.isEmpty) const Text('Nenhum convite pendente.'),
                for (final invite in invitations)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(invite['email'] as String? ?? ''),
                    trailing: Wrap(
                      children: [
                        TextButton(
                          onPressed: () => guard(context, () async {
                            final res = asJson(await api.run('autoflow:resendInvite', {'id': invite['_id']}));
                            if (context.mounted) await _copy(context, res['token'] as String);
                          }),
                          child: const Text('Reenviar'),
                        ),
                        TextButton(
                          onPressed: () => guard(context, () => api.run('autoflow:revokeInvite', {'id': invite['_id']})),
                          child: const Text('Revogar'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}
