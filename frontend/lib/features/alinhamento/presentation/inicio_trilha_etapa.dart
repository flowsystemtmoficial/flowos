import 'package:flutter/material.dart';
import 'alinhamento_theme.dart';

class InicioTrilhaEtapa extends StatelessWidget {
  final Map passo;
  final bool primeira, ultima, atual;
  final VoidCallback onTap;
  const InicioTrilhaEtapa({
    super.key,
    required this.passo,
    required this.primeira,
    required this.ultima,
    required this.atual,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final concluida = passo['ok'] == true;
    final cor = concluida
        ? const Color(0xFF34D399)
        : atual
        ? kAlnPrimary
        : kAlnTextSec;
    return SizedBox(
      width: 132,
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 10),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Container(
                    height: 2,
                    color: primeira ? Colors.transparent : kAlnBorder,
                  ),
                ),
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: concluida ? cor : kAlnSurface,
                    border: Border.all(color: cor, width: atual ? 3 : 1.5),
                    boxShadow: atual
                        ? [
                            BoxShadow(
                              color: cor.withValues(alpha: .3),
                              blurRadius: 10,
                            ),
                          ]
                        : null,
                  ),
                  child: concluida
                      ? const Icon(Icons.check, size: 13, color: kAlnBackground)
                      : null,
                ),
                Expanded(
                  child: Container(
                    height: 2,
                    color: ultima ? Colors.transparent : kAlnBorder,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                '${passo['titulo'] ?? ''}',
                textAlign: TextAlign.center,
                style: alnText(
                  11,
                  weight: atual ? FontWeight.w700 : FontWeight.w500,
                  color: atual || concluida ? Colors.white : kAlnTextSec,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
