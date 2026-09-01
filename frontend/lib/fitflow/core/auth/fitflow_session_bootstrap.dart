import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Usuário em cache carregado no boot (PWA reopen) antes do primeiro frame.
final fitflowCachedUserBootstrapProvider =
    Provider<Map<String, dynamic>?>((ref) => null);
