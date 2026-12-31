import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Garçom que já entrou neste aparelho e criou um PIN.
class GrillOperator {
  GrillOperator({
    required this.staffId,
    required this.email,
    required this.role,
    required this.app,
    required this.accessToken,
    required this.refreshToken,
    required this.pinSalt,
    required this.pinHash,
    this.failures = 0,
  });

  final String staffId;
  final String email;
  final String role;
  final String app;
  String accessToken;
  String refreshToken;
  final String pinSalt;
  final String pinHash;
  int failures;

  /// Sem token (sessão recusada) ou com PIN errado demais, volta a pedir a senha.
  bool get canUsePin => refreshToken.isNotEmpty && failures < GrillOperatorStore.maxFailures;

  Map<String, dynamic> toJson() => {
        'staffId': staffId,
        'email': email,
        'role': role,
        'app': app,
        'accessToken': accessToken,
        'refreshToken': refreshToken,
        'pinSalt': pinSalt,
        'pinHash': pinHash,
        'failures': failures,
      };

  factory GrillOperator.fromJson(Map<String, dynamic> j) => GrillOperator(
        staffId: j['staffId'] as String,
        email: j['email'] as String,
        role: j['role'] as String,
        app: j['app'] as String,
        accessToken: j['accessToken'] as String? ?? '',
        refreshToken: j['refreshToken'] as String? ?? '',
        pinSalt: j['pinSalt'] as String,
        pinHash: j['pinHash'] as String,
        failures: j['failures'] as int? ?? 0,
      );
}

/// Cards e lista de garçons guardados no aparelho.
class GrillOperatorStore {
  static const maxFailures = 5;
  static const _cardsKey = 'grill_operator_cards';
  static const _staffKey = 'grill_operator_staff';
  static const _storage = FlutterSecureStorage();

  Future<Map<String, GrillOperator>> cards() async {
    try {
      final raw = await _storage.read(key: _cardsKey);
      if (raw == null) return {};
      return (jsonDecode(raw) as Map<String, dynamic>)
          .map((id, j) => MapEntry(id, GrillOperator.fromJson(j as Map<String, dynamic>)));
    } catch (_) {
      return {};
    }
  }

  Future<void> _write(Map<String, GrillOperator> cards) =>
      _storage.write(key: _cardsKey, value: jsonEncode(cards.map((id, o) => MapEntry(id, o.toJson()))));

  Future<void> save(GrillOperator op) async {
    final all = await cards();
    all[op.staffId] = op;
    await _write(all);
  }

  /// Acompanha a rotação do refresh token; vazio invalida o PIN.
  Future<void> updateTokens(String staffId, {required String access, required String refresh}) async {
    final all = await cards();
    final op = all[staffId];
    if (op == null) return;
    op
      ..accessToken = access
      ..refreshToken = refresh;
    await _write(all);
  }

  static String _hash(String salt, String pin) {
    List<int> digest = utf8.encode('$salt:$pin');
    for (var i = 0; i < 5000; i++) {
      digest = sha256.convert(digest).bytes;
    }
    return base64Encode(digest);
  }

  static ({String salt, String hash}) newPin(String pin) {
    final random = Random.secure();
    final salt = base64Encode(List<int>.generate(16, (_) => random.nextInt(256)));
    return (salt: salt, hash: _hash(salt, pin));
  }

  Future<bool> checkPin(GrillOperator op, String pin) async {
    final ok = _hash(op.pinSalt, pin) == op.pinHash;
    op.failures = ok ? 0 : op.failures + 1;
    await save(op);
    return ok;
  }

  Future<List<Map<String, dynamic>>> cachedStaff(String org) async {
    try {
      final raw = await _storage.read(key: '$_staffKey:$org');
      if (raw == null) return [];
      return (jsonDecode(raw) as List<dynamic>).cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  Future<void> cacheStaff(String org, List<Map<String, dynamic>> staff) =>
      _storage.write(key: '$_staffKey:$org', value: jsonEncode(staff));
}
