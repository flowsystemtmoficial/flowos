import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../grill_theme.dart';
import '../providers/grill_caixa_provider.dart';

const kGrillCaixaFechadoMsg = 'Abra o caixa para iniciar as operações de venda.';

final grillCaixaIsOpenProvider = Provider<bool>((ref) {
  final caixaAsync = ref.watch(grillCaixaProvider);
  return caixaAsync.maybeWhen(
    data: (caixa) => caixa != null && caixa.status == 'aberto',
    orElse: () => false,
  );
});

void showGrillCaixaFechadoSnackBar(BuildContext context) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: const Text(kGrillCaixaFechadoMsg),
      action: SnackBarAction(
        label: 'Abrir caixa',
        onPressed: () => context.push('/grillflow/caixa'),
      ),
    ),
  );
}

bool guardGrillCaixaOpen(WidgetRef ref, BuildContext context) {
  if (ref.read(grillCaixaIsOpenProvider)) return true;
  showGrillCaixaFechadoSnackBar(context);
  return false;
}

class GrillCaixaClosedBanner extends ConsumerWidget {
  const GrillCaixaClosedBanner({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOpen = ref.watch(grillCaixaIsOpenProvider);
    if (isOpen) return const SizedBox.shrink();

    final primary = grillPrimary(context);

    return Material(
      color: Colors.transparent,
      child: Container(
        width: double.infinity,
        margin: EdgeInsets.fromLTRB(compact ? 12 : 16, compact ? 8 : 0, compact ? 12 : 16, compact ? 8 : 12),
        padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 16, vertical: compact ? 10 : 14),
        decoration: BoxDecoration(
          color: Colors.orangeAccent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(compact ? 12 : 14),
          border: Border.all(color: Colors.orangeAccent.withValues(alpha: 0.45)),
        ),
        child: Row(
          children: [
            Icon(Icons.lock_outline, color: primary, size: compact ? 18 : 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                kGrillCaixaFechadoMsg,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: compact ? 12 : 13,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
            ),
            TextButton(
              onPressed: () => context.push('/grillflow/caixa'),
              style: TextButton.styleFrom(foregroundColor: primary),
              child: Text(compact ? 'Abrir' : 'Abrir caixa', style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}
