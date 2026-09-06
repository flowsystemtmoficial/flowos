class ErrorHandler {
  static String extractMessage(dynamic error) {
    final raw = extractRawMessage(error);
    if (raw.isNotEmpty && raw != error.toString()) {
      return getFriendlyMessage(raw);
    }
    return getFriendlyMessage(error);
  }

  static bool isPlanLimitError(dynamic error) {
    final lower = extractRawMessage(error).toLowerCase();
    return lower.contains('limite do plano') ||
        lower.contains('faça upgrade') ||
        lower.contains('faca upgrade');
  }

  static String getFriendlyMessage(dynamic error) {
    final rawError = extractRawMessage(error);
    if (isNetworkError(error) || isNetworkError(rawError)) {
      return 'Sem conexão com a internet. Verifique sua conexão e tente novamente.';
    }

    final lowerError = rawError.toLowerCase();

    if (isPlanLimitError(rawError)) {
      final students = RegExp(
        r'até\s+(\d+)\s+alunos',
        caseSensitive: false,
      ).firstMatch(rawError);
      if (students != null) {
        return 'Seu plano permite até ${students.group(1)} alunos ativos. '
            'Para cadastrar mais, faça upgrade em Planos e Assinatura.';
      }
      final instructors = RegExp(
        r'até\s+(\d+)\s+instrutores',
        caseSensitive: false,
      ).firstMatch(rawError);
      if (instructors != null) {
        return 'Seu plano permite até ${instructors.group(1)} instrutores. '
            'Para cadastrar mais, faça upgrade em Planos e Assinatura.';
      }
      return 'Você atingiu o limite do plano atual. '
          'Faça upgrade em Planos e Assinatura para continuar.';
    }

    if (lowerError.contains('email ou senha incorretos') ||
        lowerError.contains('senha incorreta') ||
        lowerError.contains('invalid credentials')) {
      final attemptMatch = RegExp(
        r'tentativa (\d+) de (\d+)',
        caseSensitive: false,
      ).firstMatch(lowerError);
      if (attemptMatch != null) {
        final current = attemptMatch.group(1);
        final total = attemptMatch.group(2);
        return 'Senha incorreta. Tentativa $current de $total.';
      }
      return 'E-mail/usuário ou senha incorretos. Confira os dados e tente novamente.';
    }

    if (lowerError.contains('usuário não encontrado') ||
        lowerError.contains('não cadastrado')) {
      return 'E-mail não cadastrado. Verifique o e-mail informado ou crie uma conta.';
    }

    if (lowerError.contains('não possui permissão') ||
        lowerError.contains('organização não encontrada')) {
      return rawError;
    }

    if (lowerError.contains('muitas tentativas falhas') ||
        lowerError.contains('bloqueada')) {
      return 'Muitas tentativas incorretas. Sua conta foi temporariamente bloqueada por 15 minutos.';
    }

    if (lowerError.contains('failed to execute') ||
        lowerError.contains('error executing')) {
      return 'Não foi possível concluir a operação. Tente novamente em instantes.';
    }

    return rawError;
  }

  static String extractRawMessage(dynamic error) {
    var raw = error.toString().replaceAll('Exception: ', '').trim();
    final jsonMatch = RegExp(
      r'"errorMessage"\s*:\s*"((?:\\.|[^"\\])*)"',
    ).firstMatch(raw);
    if (jsonMatch != null) {
      return jsonMatch.group(1)!.replaceAll(r'\"', '"').trim();
    }
    return raw;
  }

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
}
