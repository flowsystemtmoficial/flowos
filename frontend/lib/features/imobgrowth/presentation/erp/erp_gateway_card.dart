import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/features/imobgrowth/data/imob_erp.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// Situação da conta Asaas e da régua por e-mail.
final erpGatewayQuery = erpQ('imob:erpGateway');

bool erpGatewayConnected(WidgetRef ref) =>
    (ref.watch(erpQueryProvider(erpGatewayQuery)).asData?.value as Map?)?['connected'] == true;

/// Boleto e Pix: conectar o Asaas, gerar o mês e ligar os lembretes.
class ErpGatewayCard extends ConsumerStatefulWidget {
  /// 'YYYY-MM' da lista aberta.
  final String month;
  const ErpGatewayCard({super.key, required this.month});

  @override
  ConsumerState<ErpGatewayCard> createState() => _ErpGatewayCardState();
}

class _ErpGatewayCardState extends ConsumerState<ErpGatewayCard> {
  bool _busy = false;

  Future<void> _run(String path, Map<String, dynamic> args, {void Function(dynamic)? onResult}) async {
    setState(() => _busy = true);
    await erpRun(context, ref, path, args, onResult: onResult);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _connect() async {
    final key = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Conectar o Asaas'),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              'Cole a chave de API da conta Asaas da imobiliária (no Asaas, em Integrações). '
              'O dinheiro dos boletos cai direto nessa conta.',
              style: imobText(13),
            ),
            const SizedBox(height: 12),
            TextField(controller: key, obscureText: true, decoration: imobInput(ctx, 'Chave de API')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Conectar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run('imob:erpConnectGateway', {'apiKey': key.text.trim()});
  }

  Future<void> _disconnect() async {
    final ok = await erpConfirm(
      context,
      'Desconectar o Asaas',
      'Os boletos em aberto serão cancelados no Asaas.',
      action: 'Desconectar',
    );
    if (!ok || !mounted) return;
    await _run('imob:erpDisconnectGateway', const {}, onResult: (r) {
      final left = erpNum((r as Map)['notCanceled']).toInt();
      if (left > 0) imobSnack(context, '$left boleto(s) não puderam ser cancelados. Confira no Asaas.', error: true);
    });
  }

  Future<void> _generate() => _run('imob:erpCreateGatewayMonth', {'month': widget.month}, onResult: (r) {
        final res = r as Map;
        final created = erpNum(res['created']).toInt();
        final failed = erpRows(res['failed']);
        imobSnack(
          context,
          failed.isEmpty
              ? '$created boleto(s) gerado(s).'
              : '$created gerado(s). ${failed.length} com erro: ${erpStr(failed.first['renterName'])}: ${erpStr(failed.first['message'])}',
          error: failed.isNotEmpty,
        );
      });

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(erpQueryProvider(erpGatewayQuery)).asData?.value as Map?;
    if (data == null) return const SizedBox.shrink();
    final connected = data['connected'] == true;
    final canConfigure = data['canConfigure'] == true;
    return ErpCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Boleto e Pix', style: imobText(14, weight: FontWeight.w800))),
          if (connected)
            ErpBadge(data['environment'] == 'sandbox' ? 'Asaas (teste)' : 'Asaas conectado', context.imob.successText),
        ]),
        const SizedBox(height: 8),
        if (!connected)
          canConfigure
              ? FilledButton(onPressed: _busy ? null : _connect, child: const Text('Conectar o Asaas'))
              : Text('Peça ao gestor para conectar o Asaas.', style: imobText(13, color: context.imob.textSec))
        else
          Wrap(spacing: 8, runSpacing: 4, children: [
            FilledButton(onPressed: _busy ? null : _generate, child: const Text('Gerar boletos do mês')),
            if (canConfigure) TextButton(onPressed: _busy ? null : _disconnect, child: const Text('Desconectar')),
          ]),
        if (canConfigure)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Lembrar o inquilino por e-mail', style: imobText(13, weight: FontWeight.w700)),
            subtitle: Text('3 dias antes, no vencimento e 3 dias depois.', style: imobText(12, color: context.imob.textSec)),
            value: data['emailReminders'] == true,
            onChanged: _busy ? null : (v) => _run('imob:erpSetRentReminders', {'enabled': v}),
          ),
      ]),
    );
  }
}
