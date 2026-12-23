import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Inscreve o aparelho Android nos tópicos de push (agenda do dia e lead novo).
/// Mesmos nomes de `servidor/src/imobgrowth/task_reminders.js`.
class ImobPush {
  ImobPush._();
  static const _key = 'imob_push_topics';
  static String? _current;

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
}
