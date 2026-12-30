// Telas desligadas para quem está logado. Sem resposta e sem cache, vale o padrão de fábrica.
// Só esconde telas no app: não substitui permissão no backend.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../auth/auth_service.dart';
import '../config/app_config.dart';
import '../network/convex_client.dart';
import 'screen_catalog.dart';

class ScreenAccessNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    final app = screenAppFor(ref.watch(appConfigProvider).flavor);
    final token = ref.watch(authTokenProvider);
    ref.watch(convexUrlProvider);
    if (app != null && token != null && token.isNotEmpty) Future.microtask(refresh);
    // Até a primeira resposta (ou offline sem cache) vale o padrão de fábrica.
    return kDefaultHidden[app] ?? const {};
  }

  String _cacheKey(String app, String token) {
    var email = '';
    try {
      final payload = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(token.split('.')[1]))));
      email = '${(payload as Map)['email'] ?? ''}'.toLowerCase();
    } catch (_) {}
    return 'screens_hidden_${app}_$email';
  }

  /// Busca no login e sempre que o app volta para a frente.
  Future<void> refresh() async {
    final app = screenAppFor(ref.read(appConfigProvider).flavor);
    final token = ref.read(authTokenProvider);
    if (app == null || token == null || token.isEmpty) return;
    final url = ref.read(convexUrlProvider);
    final key = _cacheKey(app, token);

    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getStringList(key);
    if (cached != null) _apply(cached.toSet());

    try {
      final res = await http.get(
        Uri.parse('$url/api/screens/me'),
        headers: {'Authorization': 'Bearer $token', 'X-App-Flavor': app},
      ).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return;
      final hidden = [for (final k in (jsonDecode(res.body) as Map)['hidden'] as List) '$k'];
      await prefs.setStringList(key, hidden);
      _apply(hidden.toSet());
    } catch (e) {
      debugPrint('[Telas] $e');
    }
  }

  // Sem mudança não avisa: o router não precisa reavaliar a cada busca.
  void _apply(Set<String> hidden) {
    if (!setEquals(state, hidden)) state = hidden;
  }
}

final screenAccessProvider = NotifierProvider<ScreenAccessNotifier, Set<String>>(ScreenAccessNotifier.new);

/// `true` se o caminho pode aparecer no menu e ser aberto.
final screenGateProvider = Provider<bool Function(String path)>((ref) {
  final app = screenAppFor(ref.watch(appConfigProvider).flavor);
  final hidden = ref.watch(screenAccessProvider);
  return (path) => app == null || hidden.isEmpty || !hidden.contains(screenForPath(app, path)?.key);
});
