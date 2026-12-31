import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_service.dart';
import 'offline/grill_sync_engine.dart';

/// "Trocar garçom": tenta enviar a fila com o login de quem lançou e volta para os cards.
Future<void> switchGrillOperator(WidgetRef ref) async {
  // Lidos antes das esperas: a tela pode sair no meio do caminho.
  final auth = ref.read(authStateProvider.notifier);
  final engine = ref.read(grillSyncEngineProvider.future);
  try {
    await (await engine)?.syncNow().timeout(const Duration(seconds: 5));
  } catch (_) {
    // Sem rede a fila fica no aparelho e sobe com o próximo login.
  }
  await auth.switchOperator();
}
