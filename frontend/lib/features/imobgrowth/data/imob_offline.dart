import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Última resposta boa da agenda e dos atendimentos, cifrada no aparelho, para consultar sem sinal.
/// Só leitura: gravar continua exigindo internet.
class ImobOffline {
  ImobOffline._();
  static const _keyName = 'imob_offline_key';
  static Box<String>? _box;

  /// Quando foram salvos os dados na tela. Nulo = a última consulta veio do servidor.
  static final since = ValueNotifier<DateTime?>(null);

  static Future<void> init() async {
    if (kIsWeb) return;
    try {
      await Hive.initFlutter();
      const storage = FlutterSecureStorage();
      var key = await storage.read(key: _keyName);
      if (key == null) {
        key = base64Encode(Hive.generateSecureKey());
        await storage.write(key: _keyName, value: key);
      }
      _box = await Hive.openBox<String>('imob_offline', encryptionCipher: HiveAesCipher(base64Decode(key)));
    } catch (e) {
      debugPrint('[ImobGrowth] cache offline: $e');
    }
  }

  /// Consulta o servidor e guarda a resposta; sem conexão, devolve a guardada.
  static Future<dynamic> query(String key, Future<dynamic> Function() live) async {
    final box = _box;
    if (box == null) return live();
    try {
      final value = await live().timeout(const Duration(seconds: 20));
      since.value = null;
      await box.put(key, jsonEncode({'at': DateTime.now().millisecondsSinceEpoch, 'value': value}));
      return value;
    } catch (e) {
      final saved = isUnreachable(e) ? box.get(key) : null;
      if (saved == null) rethrow;
      final data = jsonDecode(saved) as Map<String, dynamic>;
      since.value = DateTime.fromMillisecondsSinceEpoch(data['at'] as int);
      return data['value'];
    }
  }

  /// Só falta de rede ou servidor fora do ar. Recusa (sem permissão, sessão vencida) não usa o cache.
  static bool isUnreachable(Object error) =>
      error is TimeoutException ||
      RegExp(r'SocketException|ClientException|HandshakeException|Failed to fetch|Erro HTTP: 5\d\d').hasMatch('$error');

  static Future<void> clear() async {
    since.value = null;
    await _box?.clear();
  }
}
