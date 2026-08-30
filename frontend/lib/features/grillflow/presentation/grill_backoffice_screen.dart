import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_config.dart';
import '../../../core/widgets/flow_header.dart';
import 'providers/grill_pdv_config_provider.dart';

const _kTextSec = Color(0xFFC5C6C7);

class GrillBackofficeScreen extends ConsumerStatefulWidget {
  const GrillBackofficeScreen({super.key});

  @override
  ConsumerState<GrillBackofficeScreen> createState() => _GrillBackofficeScreenState();
}

class _GrillBackofficeScreenState extends ConsumerState<GrillBackofficeScreen> with SingleTickerProviderStateMixin {
  late TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final configAsync = ref.watch(grillPdvConfigNotifierProvider);
    final customersAsync = ref.watch(grillCustomersProvider);
    final primary = ref.watch(appConfigProvider).primaryColor;

    return Scaffold(
      backgroundColor: const Color(0xFF0B0C10),
      appBar: FlowHeader(
        title: 'Retaguarda PDV',
        icon: Icons.tune_outlined,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white70),
          onPressed: () => context.go('/grillflow/configuracoes'),
        ),
      ),
      body: Column(
        children: [
          TabBar(
            controller: _tabs,
            indicatorColor: primary,
            labelColor: Colors.white,
            unselectedLabelColor: _kTextSec,
            tabs: const [
              Tab(text: 'Pagamentos'),
              Tab(text: 'Taxas'),
              Tab(text: 'Setores'),
              Tab(text: 'Clientes'),
            ],
          ),
          Expanded(
            child: configAsync.when(
              data: (config) => TabBarView(
                controller: _tabs,
                children: [
                  _PaymentMethodsTab(config: config, primary: primary),
                  _FeesTab(config: config, primary: primary),
                  _SectorsTab(config: config, primary: primary),
                  customersAsync.when(
                    data: (customers) => _CustomersTab(customers: customers, primary: primary),
                    loading: () => Center(child: CircularProgressIndicator(color: primary)),
                    error: (e, _) => Center(child: Text('$e')),
                  ),
                ],
              ),
              loading: () => Center(child: CircularProgressIndicator(color: primary)),
              error: (e, _) => Center(child: Text('Erro: $e')),
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentMethodsTab extends ConsumerWidget {
  final GrillPdvConfig config;
  final Color primary;
  const _PaymentMethodsTab({required this.config, required this.primary});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SwitchListTile(
          title: const Text('Taxa de serviço ativa', style: TextStyle(color: Colors.white)),
          subtitle: Text('${config.serviceFeePercent}%', style: const TextStyle(color: _kTextSec)),
          value: config.serviceFeeEnabled,
          activeThumbColor: primary,
          onChanged: (v) => ref.read(grillPdvConfigNotifierProvider.notifier).updateConfig(serviceFeeEnabled: v),
        ),
        const Divider(color: Colors.white12),
        ...config.paymentMethods.map((pm) => ListTile(
              title: Text(pm.name, style: const TextStyle(color: Colors.white)),
              subtitle: Text(pm.type, style: const TextStyle(color: _kTextSec)),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                onPressed: () => ref.read(grillPdvConfigNotifierProvider.notifier).removePaymentMethod(pm.id),
              ),
            )),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: () async {
            final nameCtrl = TextEditingController();
            final ok = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                backgroundColor: const Color(0xFF1F2833),
                title: const Text('Nova forma', style: TextStyle(color: Colors.white)),
                content: TextField(controller: nameCtrl, style: const TextStyle(color: Colors.white)),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
                  ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
                ],
              ),
            );
            if (ok == true && nameCtrl.text.isNotEmpty) {
              await ref.read(grillPdvConfigNotifierProvider.notifier).addPaymentMethod(nameCtrl.text, 'other');
            }
          },
          icon: const Icon(Icons.add),
          label: const Text('Adicionar forma de pagamento'),
          style: ElevatedButton.styleFrom(backgroundColor: primary),
        ),
      ],
    );
  }
}

class _FeesTab extends StatelessWidget {
  final GrillPdvConfig config;
  final Color primary;
  const _FeesTab({required this.config, required this.primary});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ListTile(
          title: const Text('Taxa de serviço padrão', style: TextStyle(color: Colors.white)),
          trailing: Text('${config.serviceFeePercent}%', style: TextStyle(color: primary, fontWeight: FontWeight.bold)),
        ),
        ...config.fees.map((f) => ListTile(
              title: Text(f['name']?.toString() ?? '', style: const TextStyle(color: Colors.white)),
              subtitle: Text('${f['feeType']} — ${f['value']}', style: const TextStyle(color: _kTextSec)),
            )),
      ],
    );
  }
}

class _SectorsTab extends ConsumerWidget {
  final GrillPdvConfig config;
  final Color primary;
  const _SectorsTab({required this.config, required this.primary});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ...config.sectors.map((s) => ListTile(
              title: Text(s['name']?.toString() ?? '', style: const TextStyle(color: Colors.white)),
              leading: Icon(Icons.category_outlined, color: primary),
            )),
        ElevatedButton.icon(
          onPressed: () async {
            final ctrl = TextEditingController();
            final ok = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                backgroundColor: const Color(0xFF1F2833),
                title: const Text('Novo setor', style: TextStyle(color: Colors.white)),
                content: TextField(controller: ctrl, style: const TextStyle(color: Colors.white)),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
                  ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
                ],
              ),
            );
            if (ok == true && ctrl.text.isNotEmpty) {
              await ref.read(grillPdvConfigNotifierProvider.notifier).addSector(ctrl.text);
            }
          },
          icon: const Icon(Icons.add),
          label: const Text('Adicionar setor'),
          style: ElevatedButton.styleFrom(backgroundColor: primary),
        ),
      ],
    );
  }
}

class _CustomersTab extends ConsumerWidget {
  final List<CustomerModel> customers;
  final Color primary;
  const _CustomersTab({required this.customers, required this.primary});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ...customers.map((c) => ListTile(
              title: Text(c.name, style: const TextStyle(color: Colors.white)),
              subtitle: Text('${c.phone ?? ''} ${c.address ?? ''}', style: const TextStyle(color: _kTextSec, fontSize: 12)),
              leading: CircleAvatar(backgroundColor: primary.withValues(alpha: 0.2), child: Icon(Icons.person, color: primary)),
            )),
        ElevatedButton.icon(
          onPressed: () async {
            final nameCtrl = TextEditingController();
            final phoneCtrl = TextEditingController();
            final ok = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                backgroundColor: const Color(0xFF1F2833),
                title: const Text('Novo cliente', style: TextStyle(color: Colors.white)),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nome'), style: const TextStyle(color: Colors.white)),
                    TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Telefone'), style: const TextStyle(color: Colors.white)),
                  ],
                ),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
                  ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
                ],
              ),
            );
            if (ok == true && nameCtrl.text.isNotEmpty) {
              await ref.read(grillPdvConfigNotifierProvider.notifier).createCustomer(
                    name: nameCtrl.text,
                    phone: phoneCtrl.text.isEmpty ? null : phoneCtrl.text,
                  );
              ref.invalidate(grillCustomersProvider);
            }
          },
          icon: const Icon(Icons.person_add),
          label: const Text('Novo cliente'),
          style: ElevatedButton.styleFrom(backgroundColor: primary),
        ),
      ],
    );
  }
}
