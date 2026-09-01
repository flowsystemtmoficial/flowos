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
        errorStr.contains('connection abort') ||
        errorStr.contains('timeoutexception') ||
        errorStr.contains('timed out');
  }

  static String getFriendlyMessage(dynamic error) {
    if (isNetworkError(error)) {
      return 'Sem conexão com a internet. Verifique sua conexão e tente novamente.';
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
