import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/autoflow_providers.dart';
import '../widgets/autoflow_scaffold.dart';
import '../../../core/auth/auth_service.dart';

class AgencySettingsScreen extends ConsumerStatefulWidget {
  const AgencySettingsScreen({super.key});

  @override
  ConsumerState<AgencySettingsScreen> createState() => _AgencySettingsScreenState();
}

class _AgencySettingsScreenState extends ConsumerState<AgencySettingsScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  bool _saving = false;
  bool _loaded = false;

  void _hydrate(Map<String, dynamic> agency) {
    if (_loaded) return;
    _nameController.text = agency['name']?.toString() ?? '';
    _phoneController.text = agency['phone']?.toString() ?? '';
    _loaded = true;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(autoflowApiProvider).updateAgency({
        'name': _nameController.text.trim(),
        'phone': _phoneController.text.trim(),
      });
      ref.invalidate(agencyProvider);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Dados salvos.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao salvar: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final agencyAsync = ref.watch(agencyProvider);
    final user = ref.watch(currentUserProvider);

    return AutoflowScaffold(
      title: 'Perfil',
      currentIndex: 4,
      body: agencyAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Erro: $e')),
        data: (agency) {
          if (agency != null) _hydrate(agency);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person)),
                title: Text(user?.email ?? ''),
                subtitle: Text(user?.role ?? ''),
              ),
              const Divider(height: 32),
              Text('Dados da revenda', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Nome da revenda', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneController,
                decoration: const InputDecoration(labelText: 'Telefone', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving ? const CircularProgressIndicator() : const Text('Salvar'),
              ),
              const Divider(height: 32),
              const _InfinityPaySection(),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: () => ref.read(authStateProvider.notifier).logout(),
                icon: const Icon(Icons.logout),
                label: const Text('Sair'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _InfinityPaySection extends ConsumerStatefulWidget {
  const _InfinityPaySection();

  @override
  ConsumerState<_InfinityPaySection> createState() => _InfinityPaySectionState();
}

class _InfinityPaySectionState extends ConsumerState<_InfinityPaySection> {
  final _handleController = TextEditingController();
  final _apiKeyController = TextEditingController();
  bool _connecting = false;

  Future<void> _connect() async {
    if (_handleController.text.trim().isEmpty || _apiKeyController.text.trim().isEmpty) return;
    setState(() => _connecting = true);
    try {
      await ref.read(autoflowApiProvider).connectInfinityPay(
            handle: _handleController.text.trim(),
            apiKey: _apiKeyController.text.trim(),
          );
      ref.invalidate(infinityPayAccountProvider);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('InfinityPay conectada.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao conectar: $e')));
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accountAsync = ref.watch(infinityPayAccountProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Cobrança Pix (InfinityPay)', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        accountAsync.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text('Erro: $e'),
          data: (account) {
            final connected = account != null && account['status'] == 'connected';
            if (connected) {
              return Row(
                children: [
                  const Icon(Icons.check_circle, color: Colors.green),
                  const SizedBox(width: 8),
                  Text('Conectada como @${account['handle']}'),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _handleController,
                  decoration: const InputDecoration(labelText: 'Handle InfinityPay (@usuario)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _apiKeyController,
                  decoration: const InputDecoration(labelText: 'Chave de API', border: OutlineInputBorder()),
                  obscureText: true,
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _connecting ? null : _connect,
                  child: _connecting ? const CircularProgressIndicator() : const Text('Conectar InfinityPay'),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
