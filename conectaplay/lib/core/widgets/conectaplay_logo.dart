import 'package:flutter/material.dart';

import '../../app/theme.dart';

class ConectaplayLogo extends StatelessWidget {
  const ConectaplayLogo({
    super.key,
    this.size = 44,
    this.showText = true,
  });

  final double size;
  final bool showText;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            gradient: ConectaColors.brandGradient,
            borderRadius: BorderRadius.circular(size * 0.28),
            boxShadow: [
              BoxShadow(
                color: ConectaColors.primaryBlue.withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Icon(
            Icons.play_arrow_rounded,
            color: Colors.white,
            size: size * 0.64,
          ),
        ),
        if (showText) ...[
          const SizedBox(width: 12),
          RichText(
            text: TextSpan(
              style: TextStyle(
                fontSize: size * 0.52,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
              children: const [
                TextSpan(
                  text: 'Conecta',
                  style: TextStyle(color: ConectaColors.textPrimary),
                ),
                TextSpan(
                  text: 'Play',
                  style: TextStyle(color: ConectaColors.accentCyan),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
