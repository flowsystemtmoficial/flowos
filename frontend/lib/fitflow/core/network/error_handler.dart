import 'package:clerk_auth/clerk_auth.dart';

class ErrorHandler {
  static bool isNetworkError(dynamic error) {
    final errorStr = error.toString().toLowerCase();
    return errorStr.contains('socketexception') ||
        errorStr.contains('handshakeexception') ||
        errorStr.contains('failed host lookup') ||
        errorStr.contains('certificate_verify_failed') ||
        errorStr.contains('connection failed') ||
        errorStr.contains('clientexception') ||
        errorStr.contains('network') ||
        errorStr.contains('offline') ||
        errorStr.contains('connection closed') ||
        errorStr.contains('connection abort');
  }

  static String getFriendlyMessage(dynamic error) {
    if (isNetworkError(error)) {
      return 'Sem conexão com a internet. Verifique sua conexão e tente novamente.';
    }
    
    if (error is ClerkError) {
      if (error.code == ClerkErrorCode.serverErrorResponse) {
        final extErrors = error.errors?.errors;
        if (extErrors != null && extErrors.isNotEmpty) {
          final clerkErrCode = extErrors.first.code;
          switch (clerkErrCode) {
            case 'form_identifier_not_found':
              return 'E-mail não encontrado. Verifique e tente novamente.';
            case 'form_password_incorrect':
              return 'Senha incorreta. Por favor, tente novamente.';
            case 'form_identifier_exists':
              return 'Este e-mail já está em uso.';
            case 'form_code_incorrect':
              return 'Código de verificação incorreto.';
            case 'form_password_pwned':
              return 'Esta senha é muito fraca ou foi comprometida em vazamentos públicos.';
            case 'session_exists':
              return 'Você já está conectado.';
            default:
              return extErrors.first.message;
          }
        }
      }
      return error.message;
    }

    final rawError = error.toString().replaceAll('Exception: ', '').trim();
    final lowerError = rawError.toLowerCase();

    if (lowerError.contains('senha incorreta')) {
      final attemptMatch = RegExp(
        r'tentativa (\d+) de (\d+)',
        caseSensitive: false,
      ).firstMatch(lowerError);
      if (attemptMatch != null) {
        final current = attemptMatch.group(1);
        final total = attemptMatch.group(2);
        return 'Senha incorreta. Por favor, tente novamente (Tentativa $current de $total).';
      }
      return 'Senha incorreta. Por favor, verifique seus dados e tente novamente.';
    }

    if (lowerError.contains('usuário não encontrado')) {
      return 'E-mail não cadastrado. Verifique o e-mail informado ou crie uma conta.';
    }

    if (lowerError.contains('muitas tentativas falhas') ||
        lowerError.contains('bloqueada')) {
      return 'Muitas tentativas incorretas. Sua conta foi temporariamente bloqueada por 15 minutos.';
    }

    return rawError;
  }
}
