import 'package:flutter/material.dart';

import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'odisseia_ano_card.dart';

/// Tela dedicada em tela cheia do Plano Odisseia dentro do pilar Alinhamento.
class OdisseiaScreen extends StatelessWidget {
  const OdisseiaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.zona),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Plano Odisseia',
          style: alnText(20, weight: FontWeight.w800, spacing: -0.4),
        ),
      ),
      body: const OdisseiaAnoCard(fullScreen: true),
    );
  }
}
