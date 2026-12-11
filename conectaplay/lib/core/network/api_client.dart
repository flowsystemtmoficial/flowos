import 'package:dio/dio.dart';

import '../constants/app_env.dart';
import '../errors/app_exception.dart';

/// Cliente HTTP central preparado para futura comunicação com o backend próprio
/// do ConectaPlay.
///
/// Segurança:
/// - Não registra headers de autorização, tokens ou senhas em logs.
/// - Não possui credenciais administrativas ou tokens Sigma embutidos.
class ApiClient {
  ApiClient({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: AppEnv.apiBaseUrl,
                connectTimeout: const Duration(seconds: 12),
                receiveTimeout: const Duration(seconds: 15),
                headers: const {
                  'Accept': 'application/json',
                  'Content-Type': 'application/json',
                },
              ),
            );

  final Dio _dio;

  bool get isConfigured => AppEnv.apiBaseUrl.trim().isNotEmpty;

  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    String? bearerToken,
  }) async {
    _ensureConfigured();
    try {
      return await _dio.get<T>(
        path,
        queryParameters: queryParameters,
        options: _authOptions(bearerToken),
      );
    } on DioException catch (error) {
      throw _mapDioError(error);
    }
  }

  Future<Response<T>> post<T>(
    String path, {
    Object? data,
    String? bearerToken,
  }) async {
    _ensureConfigured();
    try {
      return await _dio.post<T>(
        path,
        data: data,
        options: _authOptions(bearerToken),
      );
    } on DioException catch (error) {
      throw _mapDioError(error);
    }
  }

  void _ensureConfigured() {
    if (!isConfigured) {
      throw const AppException(
        'Backend de produção ainda não configurado neste build.',
        code: 'BACKEND_NOT_CONFIGURED',
      );
    }
  }

  Options? _authOptions(String? bearerToken) {
    if (bearerToken == null || bearerToken.isEmpty) return null;
    return Options(headers: {'Authorization': 'Bearer $bearerToken'});
  }

  AppException _mapDioError(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        return const AppException(
          'Não foi possível conectar ao servidor. Verifique sua internet.',
          code: 'NETWORK_ERROR',
          isNetworkError: true,
        );
      case DioExceptionType.badResponse:
        final status = error.response?.statusCode;
        if (status == 401 || status == 403) {
          return const AppException(
            'Sessão expirada ou acesso não autorizado.',
            code: 'UNAUTHORIZED',
          );
        }
        return AppException(
          'Erro ao comunicar com o serviço (código ${status ?? 'desconhecido'}).',
          code: 'HTTP_${status ?? 'UNKNOWN'}',
        );
      default:
        return const AppException(
          'Ocorreu uma falha inesperada na requisição.',
          code: 'UNKNOWN_HTTP_ERROR',
        );
    }
  }
}
