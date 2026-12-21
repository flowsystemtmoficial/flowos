import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/autoflow_providers.dart';
import '../data/models.dart';
import '../widgets/autoflow_scaffold.dart';
import '../widgets/common.dart';
import 'clients/client_form_dialog.dart';

class ClientsScreen extends ConsumerStatefulWidget {
  const ClientsScreen({super.key});

  @override
  ConsumerState<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends ConsumerState<ClientsScreen> {
  static const _pageSize = 20;
  int _limit = _pageSize;
  String _search = '';
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) {
        setState(() {
          _search = value.trim();
          _limit = _pageSize;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final page = ref.watch(clientPageProvider((search: _search, limit: _limit)));

    return AutoflowScaffold(
      title: 'Clientes',
      section: AutoflowSection.clients,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showDialog<void>(context: context, builder: (_) => const ClientFormDialog()),
        icon: const Icon(Icons.add),
        label: const Text('Cliente'),
      ),
      body: PageList(
        children: [
          Text('Compradores e controle de pagamentos', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 8),
          TextField(
            onChanged: _onSearch,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Buscar por nome, e-mail ou telefone...',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          AsyncView(
            page,
            builder: (data) => Column(
              children: [
                if (data.items.isEmpty)
                  EmptyState(_search.isEmpty ? 'Nenhum cliente cadastrado.' : 'Nenhum cliente encontrado.'),
                for (final client in data.items)
                  Card(
                    child: ListTile(
                      onTap: () => context.push('/autoflow/clientes/${client.id}'),
                      leading: CircleAvatar(child: Text(client.name.isEmpty ? '?' : client.name[0].toUpperCase())),
                      title: Text(client.name),
                      subtitle: Text([
                        clientTypeLabels[client.type] ?? client.type,
                        if (client.phone?.isNotEmpty ?? false) client.phone!,
                        if (client.email?.isNotEmpty ?? false) client.email!,
                      ].join(' · ')),
                      trailing: client.hasOverdue
                          ? Chip(
                              label: const Text('Em atraso'),
                              backgroundColor: Theme.of(context).colorScheme.errorContainer,
                            )
                          : const Icon(Icons.chevron_right),
                    ),
                  ),
                if (data.hasMore)
                  TextButton(onPressed: () => setState(() => _limit += _pageSize), child: const Text('Carregar mais')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
