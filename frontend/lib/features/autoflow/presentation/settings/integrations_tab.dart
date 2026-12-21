import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/autoflow_providers.dart';
import '../../data/models.dart';
import '../../widgets/common.dart';

class IntegrationsTab extends ConsumerStatefulWidget {
  const IntegrationsTab({super.key});

  @override
  ConsumerState<IntegrationsTab> createState() => _IntegrationsTabState();
}

class _IntegrationsTabState extends ConsumerState<IntegrationsTab> {
  final _handle = TextEditingController();
  bool _connecting = false;

  @override
  void dispose() {
    _handle.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final handle = _handle.text.trim();
    if (handle.isEmpty) return;
    setState(() => _connecting = true);
    final api = ref.read(autoflowApiProvider);
    await guard(context, () async {
      await api.action('autoflow:verifyHandle', {'handle': handle});
      await api.run('infinityPay:connectAccount', {'handle': handle});
    }, success: 'InfinityPay conectada.');
    if (mounted) setState(() => _connecting = false);
  }

  @override
  Widget build(BuildContext context) {
    final api = ref.read(autoflowApiProvider);
    return AsyncView(
      ref.watch(infinityPayAccountProvider),
      builder: (Json? account) {
        final connected = account?['status'] == 'connected';
        return PageList(
          children: [
            SectionCard(
              title: 'InfinityPay',
              children: [
                const Text('Pix automático nas parcelas de vendas. O valor cai direto na sua conta InfinityPay.'),
                const SizedBox(height: 12),
                if (connected) ...[
                  InfoRow('Conectada como', '@${account!['handle']}'),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Cobrança automática'),
                    subtitle: const Text('Lembretes no vencimento'),
                    value: account['dueRemindersEnabled'] == true,
                    onChanged: (v) => guard(context, () => api.run('autoflow:setDueReminders', {'enabled': v})),
                  ),
                  OutlinedButton(
                    onPressed: () async {
                      if (!await confirm(context, 'Desconectar a InfinityPay?', action: 'Desconectar')) return;
                      if (!context.mounted) return;
                      await guard(context, () => api.run('infinityPay:disconnectAccount'));
                    },
                    child: const Text('Desconectar'),
                  ),
                ] else ...[
                  TextField(
                    controller: _handle,
                    decoration: const InputDecoration(
                      labelText: 'InfiniteTag',
                      prefixText: '\$',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _connecting ? null : _connect, child: const Text('Conectar')),
                ],
              ],
            ),
          ],
        );
      },
    );
  }
}
