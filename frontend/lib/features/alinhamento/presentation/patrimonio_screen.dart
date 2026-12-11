import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/alinhamento_repository.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'widgets/modelo_dinheiro_card.dart';

/// Tela de Patrimônio & Liberdade Real.
/// Centraliza o Termômetro da Liberdade, Modelo de Dinheiro (@gurisonhador) e os 4 Pilares do Patrimônio Líquido.
class PatrimonioScreen extends ConsumerWidget {
  const PatrimonioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AlnScaffold(
      navIndex: AlnBottomNav.financeiro,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.3)),
              ),
              child: const Icon(Icons.account_balance_rounded, color: Color(0xFF10B981), size: 20),
            ),
            const SizedBox(width: 10),
            Text('Patrimônio & Liberdade', style: alnText(18, weight: FontWeight.w800)),
          ],
        ),
      ),
      body: RefreshIndicator(
        color: const Color(0xFF10B981),
        onRefresh: () async {
          ref.invalidate(modeloDinheiroProvider);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
          children: const [
            ModeloDinheiroCard(),
          ],
        ),
      ),
    );
  }
}

