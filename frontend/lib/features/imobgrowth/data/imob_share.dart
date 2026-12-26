import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:flow_os/features/imobgrowth/data/imob_push.dart';
import 'package:flow_os/features/imobgrowth/data/imob_shared_contact.dart';

/// Recebe o "Compartilhar" do Android (`MainActivity.kt`) e abre o Novo atendimento preenchido.
class ImobShare {
  ImobShare._();
  static const _channel = MethodChannel('flowos/share');
  static bool _listening = false;

  /// Chamado pelo shell: aqui o login já passou e o roteador existe.
  static void listen() {
    if (_listening || kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    _listening = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'shared') await _take();
    });
    _take();
  }

  static Future<void> _take() async {
    try {
      final data = await _channel.invokeMapMethod<String, String>('takeShared');
      if (data == null) return;
      final vcard = data['vcard'] ?? '';
      final contact =
          vcard.isNotEmpty ? ImobSharedContact.fromVcard(vcard) : ImobSharedContact.fromText(data['text'] ?? '');
      if (!contact.isEmpty) await imobOpenRoute('/imobgrowth/leads/novo', extra: contact);
    } catch (e) {
      debugPrint('[ImobGrowth] compartilhar: $e');
    }
  }
}
