import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Redireciona para a tela raiz de patrocinadores (lista embutida).
class SponsorsListPage extends StatelessWidget {
  const SponsorsListPage({super.key});

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) {
        context.go('/admin/academia/patrocinadores');
      }
    });
    return const Scaffold(
      backgroundColor: Color(0xFF000000),
      body: Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00F0FF)),
        ),
      ),
    );
  }
}
