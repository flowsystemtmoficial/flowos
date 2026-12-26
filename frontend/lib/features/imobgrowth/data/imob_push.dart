import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flow_os/core/router/router.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// Abre uma tela a partir de fora do app (notificação ou "Compartilhar").
Future<void> imobOpenRoute(String route, {Object? extra}) async {
  final context = rootNavigatorKey.currentContext;
  if (context == null) return;
  final router = GoRouter.of(context);
  // `go` não passa pelo PopScope: em formulário aberto, pergunta antes.
  final current = router.routerDelegate.currentConfiguration.last.matchedLocation;
  if (current.startsWith('/imobgrowth/imoveis/') || current == '/imobgrowth/leads/novo') {
    if (!await imobConfirmDiscard(context) || !context.mounted) return;
  }
  router.go(route, extra: extra);
}

/// Inscreve o aparelho Android nos tópicos de push (agenda do dia e lead novo).
/// Mesmos nomes de `servidor/src/imobgrowth/task_reminders.js`.
class ImobPush {
  ImobPush._();
  static const _key = 'imob_push_topics';
  static String? _current;
  static bool _listening = false;

  /// O gestor também recebe o que está sem responsável (tópico do cliente).
  static Future<void> sync({required String tenantId, String? memberId, required bool isManager}) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android || tenantId.isEmpty) return;
    final topics = [
      if (isManager) 'imob_tenant_$tenantId',
      if (memberId != null) 'imob_user_$memberId',
    ];
    final signature = topics.join(',');
    if (_current == signature) return;
    _current = signature;
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      final messaging = FirebaseMessaging.instance;
      await _listen(messaging);
      await messaging.requestPermission();
      final prefs = await SharedPreferences.getInstance();
      // Outro login no mesmo aparelho: para de receber o que era do anterior.
      for (final old in prefs.getStringList(_key) ?? const <String>[]) {
        if (!topics.contains(old)) await messaging.unsubscribeFromTopic(old);
      }
      for (final topic in topics) {
        await messaging.subscribeToTopic(topic);
      }
      await prefs.setStringList(_key, topics);
    } catch (e) {
      _current = null;
      debugPrint('[ImobGrowth] push: $e');
    }
  }

  /// Toque na notificação (app fechado ou em segundo plano) e aviso com o app aberto.
  static Future<void> _listen(FirebaseMessaging messaging) async {
    if (_listening) return;
    _listening = true;
    FirebaseMessaging.onMessageOpenedApp.listen((m) => _open(m.data));
    FirebaseMessaging.onMessage.listen(_show);
    final first = await messaging.getInitialMessage();
    if (first != null) await _open(first.data);
  }

  static String? _route(Map<String, dynamic> data) {
    final route = '${data['route'] ?? ''}';
    return route.startsWith('/imobgrowth/') ? route : null;
  }

  static void _refresh() {
    final context = rootNavigatorKey.currentContext;
    if (context == null) return;
    ProviderScope.containerOf(context, listen: false)
      ..invalidate(imobLeadsProvider)
      ..invalidate(imobLeadDetailProvider)
      ..invalidate(imobTasksProvider)
      ..invalidate(imobWeekTasksProvider);
  }

  static Future<void> _open(Map<String, dynamic> data) async {
    final route = _route(data);
    if (route == null) return;
    _refresh();
    await imobOpenRoute(route);
  }

  /// Com o app aberto o Android não mostra a notificação: aparece como aviso na própria tela.
  static void _show(RemoteMessage message) {
    _refresh();
    final notification = message.notification;
    final messenger = scaffoldMessengerKey.currentState;
    if (notification == null || messenger == null) return;
    final text = [notification.title, notification.body].whereType<String>().join(' · ');
    messenger.showSnackBar(SnackBar(
      content: Text(text),
      duration: const Duration(seconds: 6),
      persist: false,
      action: _route(message.data) == null ? null : SnackBarAction(label: 'Abrir', onPressed: () => _open(message.data)),
    ));
  }
}
