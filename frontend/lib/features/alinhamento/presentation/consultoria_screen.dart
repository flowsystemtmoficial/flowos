import 'package:flutter/material.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';

/// Tela de Consultoria do Triforce
class ConsultoriaScreen extends StatelessWidget {
  const ConsultoriaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AlnScaffold(
      backgroundColor: kAlnBackground,
      bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.consultoria),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/icons/consultant.png',
              width: 22,
              height: 22,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 10),
            Text('Consultoria', style: alnText(18, weight: FontWeight.w800)),
          ],
        ),
      ),
      body: const SizedBox.shrink(),
    );
  }
}
