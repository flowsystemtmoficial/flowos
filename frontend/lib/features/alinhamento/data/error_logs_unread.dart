import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/convex_client.dart';

const _kLastSeenPref = 'aln_error_logs_last_seen_ms';

/// Quantidade de logs de erro abertos com ocorrência mais recente que a última
/// visita à tela "Logs de Erros". Não exige backend novo: a "leitura" fica no
/// aparelho (SharedPreferences) e é comparada com `lastSeenAt` de cada log.
class ErrorLogsUnreadNotifier extends Notifier<int> {
  Timer? _timer;
  int _lastSeenMs = 0;
  bool _carregou = false;

  @override
  int build() {
    ref.onDispose(() => _timer?.cancel());
    _iniciar();
    return 0;
  }

  Future<void> _iniciar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _lastSeenMs = prefs.getInt(_kLastSeenPref) ?? 0;
    } catch (_) {}
    _carregou = true;
    await atualizar();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => atualizar());
  }

  Future<void> atualizar() async {
    if (!_carregou) return;
    try {
      final res = await ref.read(convexClientProvider).query('app_errors:list', {
        'status': 'open',
        'limit': 200,
      });
      var n = 0;
      for (final l in (res as List? ?? const [])) {
        if (l is! Map) continue;
        final ts = DateTime.tryParse('${l['lastSeenAt'] ?? ''}');
        if (ts != null && ts.millisecondsSinceEpoch > _lastSeenMs) n++;
      }
      state = n;
    } catch (_) {
      // Sem permissão/rede: não mostra bullet.
    }
  }

  /// Chamado quando a tela de logs é aberta/atualizada: zera o bullet.
  Future<void> marcarComoLidos() async {
    _lastSeenMs = DateTime.now().millisecondsSinceEpoch;
    state = 0;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kLastSeenPref, _lastSeenMs);
    } catch (_) {}
  }
}

final errorLogsUnreadProvider =
    NotifierProvider<ErrorLogsUnreadNotifier, int>(ErrorLogsUnreadNotifier.new);

/// Bullet vermelho de "há logs não lidos".
class UnreadDot extends StatelessWidget {
  final double size;
  const UnreadDot({super.key, this.size = 8});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: const Color(0xFFEF4444),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFEF4444).withValues(alpha: 0.6),
              blurRadius: 4,
            ),
          ],
        ),
      );
}
