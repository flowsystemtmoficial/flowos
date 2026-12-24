import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/features/imobgrowth/data/imob_erp.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

class ErpContractsScreen extends ConsumerWidget {
  const ErpContractsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ErpPage(
        title: 'Contratos',
        tab: '/imobgrowth/gestao/contratos',
        trailing: FilledButton.icon(
          onPressed: () => context.go('/imobgrowth/gestao/contratos/novo'),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Novo'),
        ),
        children: erpAsync(ref.watch(erpContractsProvider), (contracts) => [
              if (contracts.isEmpty) const ErpEmpty('Nenhum contrato de aluguel ainda.'),
              for (final c in contracts)
                ErpCard(
                  onTap: () => context.go('/imobgrowth/gestao/contratos/${c.id}'),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(c.propertyTitle, style: imobText(14.5, weight: FontWeight.w800)),
                        const SizedBox(height: 3),
                        Text('${c.renterName} · ${erpMoney(c.rentAmount)} · dia ${c.dueDay} · desde ${erpDate(c.startDate)}',
                            style: imobText(12.5, color: context.imob.textSec)),
                      ]),
                    ),
                    const SizedBox(width: 8),
                    if (!c.isActive)
                      ErpBadge('Encerrado', context.imob.textSec)
                    else if (c.overdueCount > 0)
                      ErpBadge('${c.overdueCount} em atraso', context.imob.danger)
                    else
                      ErpBadge('Em dia', context.imob.successText),
                  ]),
                ),
            ]),
      );
}
