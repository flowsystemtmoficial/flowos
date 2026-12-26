import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/widgets/flow_error_view.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'alinhamento_theme.dart';

const _kStatus = {
  'contato': 'Contato',
  'teste': 'Em teste',
  'pagando': 'Pagou, aguardando 30 dias',
  'liberada': 'Liberada',
  'premiada': 'Premiada',
  'cancelada': 'Cancelada',
};

/// Triforce › ImobGrowth › Clientes › Indicações e parceiros.
Future<void> showImobReferrals(BuildContext context) => showDialog<void>(
      context: context,
      builder: (_) => const Dialog(
        backgroundColor: kAlnSurface,
        child: SizedBox(width: 560, height: 640, child: _Referrals()),
      ),
    );

class _Referrals extends ConsumerStatefulWidget {
  const _Referrals();

  @override
  ConsumerState<_Referrals> createState() => _ReferralsState();
}

class _ReferralsState extends ConsumerState<_Referrals> {
  final _name = TextEditingController();
  final _whatsapp = TextEditingController();
  String? _tenantId;
  String? _by; // 't:<id>' cliente, 'p:<id>' parceiro
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _whatsapp.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function(ImobGrowthRepository repo) action) async {
    setState(() => _error = null);
    try {
      await action(ref.read(imobGrowthRepositoryProvider));
      ref.invalidate(imobAdminReferralsProvider);
    } catch (e) {
      if (mounted) setState(() => _error = '$e'.replaceFirst('Exception: ', ''));
    }
  }

  void _copy(String code) {
    Clipboard.setData(ClipboardData(text: ImobUrls.referral(code)));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Link copiado.')));
  }

  @override
  Widget build(BuildContext context) {
    final tenants = ref.watch(imobAdminTenantsProvider).valueOrNull ?? const <ImobTenant>[];
    return ref.watch(imobAdminReferralsProvider).when(
          loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
          error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(imobAdminReferralsProvider)),
          data: (data) {
            final items = [for (final i in (data['items'] as List? ?? const [])) i as Map];
            final partners = [for (final p in (data['partners'] as List? ?? const [])) p as Map];
            final reward = data['partnerReward'];
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Row(children: [
                  Expanded(child: Text('Indicações e parceiros', style: alnText(17, weight: FontWeight.w800))),
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: kAlnTextSec)),
                ]),
                Text(
                  'Cliente ganha 1 mês grátis automaticamente. Parceiro recebe R\$ $reward, pagos por você.',
                  style: alnText(12, color: kAlnTextSec),
                ),
                if (_error != null) Text(_error!, style: alnText(12, color: Colors.redAccent)),
                const SizedBox(height: 16),

                Text('Indicações (${items.length})', style: alnText(14, weight: FontWeight.w800)),
                if (items.isEmpty) Text('Nenhuma ainda.', style: alnText(12.5, color: kAlnTextSec)),
                for (final i in items)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${i['name'] ?? 'Sem nome'}', style: alnText(13.5, weight: FontWeight.w700)),
                    subtitle: Text(
                      'Por ${i['referrerName'] ?? i['partnerName'] ?? '—'} · ${_kStatus[i['status']] ?? i['status']}'
                      '${i['partnerWhatsapp'] == null ? '' : ' · ${i['partnerWhatsapp']}'}',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                    trailing: i['partnerName'] != null && i['status'] == 'liberada'
                        ? FilledButton(
                            onPressed: () => _run((r) => r.adminSetReferral({'id': i['id'], 'paid': true})),
                            child: Text('Paguei R\$ $reward'),
                          )
                        : null,
                  ),
                const Divider(height: 32),

                Text('Parceiros', style: alnText(14, weight: FontWeight.w800)),
                for (final p in partners)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${p['name']}', style: alnText(13.5)),
                    subtitle: Text(ImobUrls.referral('${p['code']}'), style: alnText(11, color: kAlnTextSec)),
                    trailing: IconButton(
                      tooltip: 'Copiar link',
                      icon: const Icon(Icons.copy_rounded, size: 16, color: kAlnTextSec),
                      onPressed: () => _copy('${p['code']}'),
                    ),
                  ),
                TextField(controller: _name, style: alnText(14), decoration: const InputDecoration(labelText: 'Nome do parceiro')),
                TextField(controller: _whatsapp, style: alnText(14), decoration: const InputDecoration(labelText: 'WhatsApp')),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton(
                    onPressed: () => _run((r) async {
                      await r.adminSaveReferralPartner(name: _name.text.trim(), whatsapp: _whatsapp.text.trim());
                      _name.clear();
                      _whatsapp.clear();
                    }),
                    child: const Text('Cadastrar parceiro'),
                  ),
                ),
                const Divider(height: 32),

                Text('Vincular manualmente', style: alnText(14, weight: FontWeight.w800)),
                DropdownButtonFormField<String>(
                  initialValue: _tenantId,
                  isExpanded: true,
                  dropdownColor: kAlnSurface,
                  style: alnText(14),
                  decoration: const InputDecoration(labelText: 'Cliente indicado'),
                  items: [for (final t in tenants) DropdownMenuItem(value: t.id, child: Text(t.name))],
                  onChanged: (v) => setState(() => _tenantId = v),
                ),
                DropdownButtonFormField<String>(
                  initialValue: _by,
                  isExpanded: true,
                  dropdownColor: kAlnSurface,
                  style: alnText(14),
                  decoration: const InputDecoration(labelText: 'Quem indicou'),
                  items: [
                    for (final t in tenants) DropdownMenuItem(value: 't:${t.id}', child: Text(t.name)),
                    for (final p in partners) DropdownMenuItem(value: 'p:${p['id']}', child: Text('${p['name']} (parceiro)')),
                  ],
                  onChanged: (v) => setState(() => _by = v),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton(
                    onPressed: _tenantId == null || _by == null
                        ? null
                        : () => _run((r) => r.adminSetReferral({
                              'tenantId': _tenantId,
                              if (_by!.startsWith('t:')) 'referrerTenantId': _by!.substring(2),
                              if (_by!.startsWith('p:')) 'partnerId': _by!.substring(2),
                            })),
                    child: const Text('Vincular'),
                  ),
                ),
              ],
            );
          },
        );
  }
}
