import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/autoflow_providers.dart';
import '../widgets/autoflow_scaffold.dart';

class ClientsScreen extends ConsumerWidget {
  const ClientsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clientsAsync = ref.watch(clientsProvider);

    return AutoflowScaffold(
      title: 'Clientes',
      currentIndex: 1,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _newClientDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Cliente'),
      ),
      body: clientsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Erro: $e')),
        data: (clients) {
          if (clients.isEmpty) return const Center(child: Text('Nenhum cliente cadastrado ainda.'));
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(clientsProvider),
            child: ListView.builder(
              itemCount: clients.length,
              itemBuilder: (context, index) {
                final c = clients[index];
                return ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                  title: Text(c.name),
                  subtitle: Text(c.phone ?? c.email ?? ''),
                );
              },
            ),
          );
        },
      ),
    );
  }

  Future<void> _newClientDialog(BuildContext context, WidgetRef ref) async {
    final nameController = TextEditingController();
    final phoneController = TextEditingController();
    final emailController = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Novo cliente'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Nome *')),
            TextField(controller: phoneController, decoration: const InputDecoration(labelText: 'Telefone')),
            TextField(controller: emailController, decoration: const InputDecoration(labelText: 'E-mail')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Salvar')),
        ],
      ),
    );
    if (result != true || nameController.text.trim().isEmpty) return;
    await ref.read(autoflowApiProvider).createClient({
      'name': nameController.text.trim(),
      'phone': phoneController.text.trim().isEmpty ? null : phoneController.text.trim(),
      'email': emailController.text.trim().isEmpty ? null : emailController.text.trim(),
    });
    ref.invalidate(clientsProvider);
  }
}
