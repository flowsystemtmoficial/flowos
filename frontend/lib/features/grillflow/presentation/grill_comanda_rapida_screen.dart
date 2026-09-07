import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/flow_header.dart';
import 'grill_theme.dart';
import 'widgets/grill_counter_sale_panel.dart';
import 'widgets/grill_page_scaffold.dart';

/// Tela dedicada de venda avulsa no balcão (comanda rápida).
class GrillComandaRapidaScreen extends ConsumerWidget {
  const GrillComandaRapidaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GrillPageScaffold(
      appBar: FlowHeader(
        title: 'Comanda Rápida',
        icon: Icons.shopping_bag_outlined,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              grillPopOrHome(context);
            }
          },
        ),
      ),
      body: const SafeArea(child: GrillCounterSalePanel()),
    );
  }
}
