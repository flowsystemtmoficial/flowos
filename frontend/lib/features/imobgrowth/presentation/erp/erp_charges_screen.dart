import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/features/imobgrowth/data/imob_erp.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_charge_card.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_gateway_card.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// Cobranças que vencem no mês, mais as atrasadas de meses anteriores.
class ErpChargesScreen extends ConsumerStatefulWidget {
  const ErpChargesScreen({super.key});

  @override
  ConsumerState<ErpChargesScreen> createState() => _ErpChargesScreenState();
}

class _ErpChargesScreenState extends ConsumerState<ErpChargesScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  void _move(int delta) => setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    final month = erpIso(_month).substring(0, 7);
    return ErpPage(
      title: 'Cobranças',
      tab: '/imobgrowth/gestao/cobrancas',
      children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(tooltip: 'Mês anterior', onPressed: () => _move(-1), icon: const Icon(Icons.chevron_left_rounded)),
          Text(erpMonth(month), style: imobText(16, weight: FontWeight.w800)),
          IconButton(tooltip: 'Próximo mês', onPressed: () => _move(1), icon: const Icon(Icons.chevron_right_rounded)),
        ]),
        ErpGatewayCard(month: month),
        ...erpAsync(ref.watch(erpMonthChargesProvider(month)), (list) {
          double sum(Iterable<ErpCharge> items) => items.fold(0, (s, c) => s + c.total);
          return [
            if (list.isEmpty)
              const ErpEmpty('Nada vence neste mês.')
            else
              Text(
                'A receber ${erpMoney(sum(list.where((c) => c.isOpen)))} · '
                'recebido ${erpMoney(sum(list.where((c) => c.status == 'paid')))} · '
                'atrasado ${erpMoney(sum(list.where((c) => c.isOverdue)))}',
                textAlign: TextAlign.center,
                style: imobText(13, color: context.imob.textSec),
              ),
            for (final c in list) ErpChargeCard(charge: c),
          ];
        }),
      ],
    );
  }
}
