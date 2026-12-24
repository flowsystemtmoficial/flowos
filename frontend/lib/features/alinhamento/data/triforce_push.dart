import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/web_utils.dart';
import 'alinhamento_repository.dart';

/// Recebe os avisos do service worker com o Triforce aberto (toca o "ding" e atualiza o sino)
/// e reenvia a inscrição deste navegador ao servidor, caso ela já exista.
final triforcePushProvider = Provider<void>((ref) {
  listenWebPush((json) {
    var titulo = '';
    try {
      titulo = '${(jsonDecode(json) as Map)['titulo'] ?? ''}';
    } catch (_) {}
    ref.invalidate(lembretesProvider);
    playWebNotificationSound(success: !titulo.startsWith('❌'));
  });
  ref.onDispose(() => listenWebPush(null));
  unawaited(_sincronizar(ref.read(alinhamentoRepositoryProvider)));
});

Future<void> _sincronizar(AlinhamentoRepository repo) async {
  try {
    if (await webPushStatus() != 'on') return;
    final sub = await currentWebPushSubscription();
    if (sub.isEmpty) return;
    await repo.pushInscrever(Map<String, dynamic>.from(jsonDecode(sub) as Map));
  } catch (e) {
    debugPrint('Push do Triforce: $e');
  }
}

/// Liga os avisos neste navegador (chamar a partir de um clique). Devolve a mensagem de erro, ou nulo.
Future<String?> ativarAvisos(AlinhamentoRepository repo) async {
  if (!await askWebPushPermission()) {
    return 'Permissão negada. Libere as notificações nas configurações do site.';
  }
  try {
    final chave = await repo.pushChave();
    if (chave == null) return 'O servidor ainda não está configurado para enviar avisos.';
    final sub = await subscribeWebPush(chave);
    if (sub.isEmpty) return 'O navegador não conseguiu ativar os avisos.';
    await repo.pushInscrever(Map<String, dynamic>.from(jsonDecode(sub) as Map));
    return null;
  } catch (e) {
    debugPrint('Push do Triforce: $e');
    await unsubscribeWebPush();
    return 'Não foi possível ativar os avisos agora.';
  }
}

Future<void> desativarAvisos(AlinhamentoRepository repo) async {
  final endpoint = await unsubscribeWebPush();
  if (endpoint.isEmpty) return;
  try {
    await repo.pushRemover(endpoint);
  } catch (e) {
    // O servidor apaga sozinho no próximo envio (inscrição expirada).
    debugPrint('Push do Triforce: $e');
  }
}
