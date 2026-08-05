import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import '../../../core/constants/constants.dart';
import '../data/models/caixa_model.dart';
import '../../auth/presentation/providers/auth_provider.dart';

final grillCaixaProvider = AutoDisposeAsyncNotifierProvider<GrillCaixaNotifier, CaixaModel?>(
  GrillCaixaNotifier.new,
);

class GrillCaixaNotifier extends AutoDisposeAsyncNotifier<CaixaModel?> {
  Timer? _timer;

  @override
  Future<CaixaModel?> build() async {
    final authState = ref.watch(authProvider);
    if (!authState.isAuthenticated || authState.token == null) {
      return null;
    }
    
    // Configura o polling (se ainda não existir)
    _timer ??= Timer.periodic(const Duration(seconds: 5), (_) {
      ref.invalidateSelf();
    });

    ref.onDispose(() {
      _timer?.cancel();
    });

    return _fetchCaixaStatus(authState.token!);
  }

  Future<CaixaModel?> _fetchCaixaStatus(String token) async {
    try {
      final response = await http.post(
        Uri.parse('$kApiBaseUrl/query'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'path': 'grill:getCaixa',
          'args': {},
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success' && data['value'] != null) {
          return CaixaModel.fromJson(data['value']);
        }
      }
      return null;
    } catch (e) {
      throw Exception('Erro ao buscar status do caixa: $e');
    }
  }

  Future<void> abrirCaixa(String openedBy, double initialBalance) async {
    final authState = ref.read(authProvider);
    if (!authState.isAuthenticated || authState.token == null) return;

    try {
      final response = await http.post(
        Uri.parse('$kApiBaseUrl/mutation'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${authState.token}',
        },
        body: jsonEncode({
          'path': 'grill:abrirCaixa',
          'args': {
            'openedBy': openedBy,
            'initialBalance': initialBalance,
          },
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          ref.invalidateSelf();
        } else {
          throw Exception(data['errorMessage'] ?? 'Erro desconhecido');
        }
      } else {
        throw Exception('Erro no servidor');
      }
    } catch (e) {
      rethrow;
    }
  }

  Future<void> fecharCaixa(String caixaId) async {
    final authState = ref.read(authProvider);
    if (!authState.isAuthenticated || authState.token == null) return;

    try {
      final response = await http.post(
        Uri.parse('$kApiBaseUrl/mutation'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${authState.token}',
        },
        body: jsonEncode({
          'path': 'grill:fecharCaixa',
          'args': {
            'id': caixaId,
          },
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          ref.invalidateSelf();
        } else {
          throw Exception(data['errorMessage'] ?? 'Erro desconhecido');
        }
      } else {
        throw Exception('Erro no servidor');
      }
    } catch (e) {
      rethrow;
    }
  }
}
