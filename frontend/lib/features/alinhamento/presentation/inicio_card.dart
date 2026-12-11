import 'package:flutter/material.dart';

import 'alinhamento_theme.dart';

class InicioCard extends StatelessWidget {
  final Widget child;
  const InicioCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: .055),
          kAlnPrimary.withValues(alpha: .045),
        ],
      ),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: Colors.white.withValues(alpha: .1)),
    ),
    child: child,
  );
}
