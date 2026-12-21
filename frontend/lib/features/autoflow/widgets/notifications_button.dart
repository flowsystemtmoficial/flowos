import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/autoflow_providers.dart';
import 'common.dart';

/// Sino com contador; abre a central de notificações.
class NotificationsButton extends ConsumerWidget {
  const NotificationsButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(notificationsProvider).valueOrNull ?? const [];
    final unread = list.where((n) => n['status'] == 'unread').length;
    return IconButton(
      tooltip: 'Notificações',
      icon: Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: const Icon(Icons.notifications_outlined)),
      onPressed: () {
        ref.read(autoflowApiProvider).refresh();
        showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => const _NotificationsSheet());
      },
    );
  }
}

class _NotificationsSheet extends ConsumerWidget {
  const _NotificationsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final api = ref.read(autoflowApiProvider);
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.7,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
            child: Row(
              children: [
                Expanded(child: Text('Notificações', style: Theme.of(context).textTheme.titleLarge)),
                TextButton(
                  onPressed: () => guard(context, () => api.run('autoflow:notificationsReadAll')),
                  child: const Text('Marcar todas'),
                ),
                TextButton(
                  onPressed: () => guard(context, () => api.run('autoflow:notificationsClear')),
                  child: const Text('Limpar'),
                ),
              ],
            ),
          ),
          Expanded(
            child: AsyncView(
              ref.watch(notificationsProvider),
              builder: (list) => list.isEmpty
                  ? const EmptyState('Nenhuma notificação.')
                  : ListView(
                      children: [
                        for (final item in list)
                          ListTile(
                            leading: Icon(item['status'] == 'unread' ? Icons.circle : Icons.circle_outlined, size: 12),
                            title: Text(
                              item['title'] as String? ?? '',
                              style: TextStyle(fontWeight: item['status'] == 'unread' ? FontWeight.bold : null),
                            ),
                            subtitle: Text(item['message'] as String? ?? ''),
                            onTap: item['status'] == 'unread'
                                ? () => guard(context, () => api.run('autoflow:notificationRead', {'id': item['_id']}))
                                : null,
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
