import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../grill_theme.dart';
import '../../core/grill_access.dart';
import '../providers/grill_caixa_provider.dart';

const kGrillCaixaFechadoMsg = 'Abra o caixa para iniciar as operações de venda.';

final grillCaixaIsOpenProvider = Provider<bool>((ref) {
  final caixaAsync = ref.watch(grillCaixaProvider);
  return caixaAsync.maybeWhen(
    data: (caixa) => caixa != null && caixa.status == 'aberto',
    orElse: () => false,
  );
});

void showGrillCaixaFechadoSnackBar(BuildContext context, {bool showOpenAction = true}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        showOpenAction
            ? kGrillCaixaFechadoMsg
            : 'Caixa fechado — aguarde o responsável abrir o turno.',
      ),
      action: showOpenAction
          ? SnackBarAction(
              label: 'Abrir caixa',
              onPressed: () => context.push('/grillflow/caixa'),
            )
          : null,
    ),
  );
}

bool guardGrillCaixaOpen(WidgetRef ref, BuildContext context) {
  if (ref.read(grillCaixaIsOpenProvider)) return true;
  final garcomMode = ref.read(grillGarcomModeProvider);
  showGrillCaixaFechadoSnackBar(context, showOpenAction: !garcomMode);
  return false;
}

class GrillCaixaClosedBanner extends ConsumerWidget {
  const GrillCaixaClosedBanner({
    super.key,
    this.compact = false,
    this.prominent = false,
    this.showOpenAction = true,
  });

  final bool compact;
  final bool prominent;
  final bool showOpenAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOpen = ref.watch(grillCaixaIsOpenProvider);
    if (isOpen) return const SizedBox.shrink();

    final primary = grillPrimary(context);
    final message = showOpenAction
        ? kGrillCaixaFechadoMsg
        : 'Caixa fechado — aguarde o responsável abrir o turno.';

    if (prominent) {
      return ColoredBox(
        color: const Color(0xFF3D2200),
        child: SafeArea(
          bottom: false,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Colors.orangeAccent.withValues(alpha: 0.55)),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_rounded, color: Colors.orangeAccent.shade200, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Turno ainda não aberto',
                        style: TextStyle(
                          color: Colors.orangeAccent.shade100,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        message,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                if (showOpenAction)
                  TextButton(
                    onPressed: () => context.push('/grillflow/caixa'),
                    style: TextButton.styleFrom(foregroundColor: primary),
                    child: const Text('Abrir caixa', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
              ],
            ),
          ),
        ),
      );
    }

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
                message,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: compact ? 12 : 13,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
            ),
            if (showOpenAction)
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
