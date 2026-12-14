import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/convex_client.dart';

/// Quantidade de conversas da Central de Atendimento (Operação) com mensagens
/// não lidas. Usa o mesmo endpoint da tela (`communications:listConversations`)
/// e atualiza a cada 30 s. A tela chama [atualizar] após carregar/abrir uma
/// conversa para o bullet acompanhar em tempo real.
class AtendimentoUnreadNotifier extends Notifier<int> {
  Timer? _timer;
  bool _buscando = false;

  @override
  int build() {
    ref.onDispose(() => _timer?.cancel());
    Future.microtask(atualizar);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => atualizar());
    return 0;
  }

  Future<void> atualizar() async {
    if (_buscando) return;
    _buscando = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token');
      final res = await ref.read(convexClientProvider).query(
        'communications:listConversations',
        {
          'provider': 'all',
          if (token != null && token.isNotEmpty) 'token': token,
          'appContext': 'triforce',
        },
      );
      var n = 0;
      for (final c in (res as List? ?? const [])) {
        if (c is! Map) continue;
        final raw = c['unreadCount'];
        final count = raw is int
            ? raw
            : (int.tryParse('$raw') ?? (c['unread'] == true ? 1 : 0));
        if (count > 0) n++;
      }
      state = n;
    } catch (_) {
      // Sem permissão/rede: mantém o último valor.
    } finally {
      _buscando = false;
    }
  }
}

final atendimentoUnreadProvider =
    NotifierProvider<AtendimentoUnreadNotifier, int>(AtendimentoUnreadNotifier.new);
