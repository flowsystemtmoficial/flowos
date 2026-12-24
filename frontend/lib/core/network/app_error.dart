import 'dart:async';
import 'dart:convert';

/// Erro traduzido para quem usa o app. Nunca carrega HTML nem stack trace.
class AppError {
  const AppError({
    required this.tipo,
    required this.titulo,
    required this.mensagem,
    this.detalhe,
  });

  final AppErrorTipo tipo;
  final String titulo;
  final String mensagem;

  /// Texto curto para "Detalhes técnicos".
  final String? detalhe;

  /// Erro que costuma passar sozinho: vale a pena tentar de novo automaticamente.
  bool get passageiro =>
      tipo == AppErrorTipo.servidorFora ||
      tipo == AppErrorTipo.semConexao ||
      tipo == AppErrorTipo.muitasTentativas;

  static AppError de(Object error) {
    final texto = error.toString().replaceFirst('Exception: ', '').trim();
    final status = int.tryParse(RegExp(r'Erro HTTP:? (\d{3})').firstMatch(texto)?.group(1) ?? '');
    final detalhe = status != null ? 'Erro HTTP $status' : _resumo(texto);

    if (status == 502 || status == 503 || status == 504) {
      return AppError(
        tipo: AppErrorTipo.servidorFora,
        titulo: 'Voltamos já já',
        mensagem: 'O servidor está reiniciando. Seus dados estão seguros.',
        detalhe: detalhe,
      );
    }
    if (error is TimeoutException || _semRede.hasMatch(texto)) {
      return AppError(
        tipo: AppErrorTipo.semConexao,
        titulo: 'Sem conexão com o servidor',
        mensagem: 'Verifique sua internet. Se estiver tudo certo, voltamos em instantes.',
        detalhe: detalhe,
      );
    }
    if (status == 429) {
      return AppError(
        tipo: AppErrorTipo.muitasTentativas,
        titulo: 'Só um instante',
        mensagem: 'Muitas tentativas seguidas. Aguarde um pouco.',
        detalhe: detalhe,
      );
    }
    if (status == 401 || status == 403) {
      return AppError(
        tipo: AppErrorTipo.semAcesso,
        titulo: 'Sem acesso a esta tela',
        mensagem: _doServidor(texto) ?? 'Entre novamente ou peça permissão ao administrador.',
        detalhe: detalhe,
      );
    }
    return AppError(
      tipo: AppErrorTipo.outro,
      titulo: 'Algo não carregou',
      mensagem: _doServidor(texto) ?? 'Tente novamente em instantes.',
      detalhe: detalhe,
    );
  }

  static final _semRede = RegExp(
    r'ClientException|SocketException|Failed to fetch|XMLHttpRequest|Connection (refused|closed|reset)|TimeoutException|HandshakeException',
    caseSensitive: false,
  );

  /// Mensagem escrita pelo servidor, quando existe e é legível.
  static String? _doServidor(String texto) {
    final inicio = texto.indexOf('{');
    if (inicio >= 0) {
      try {
        final corpo = jsonDecode(texto.substring(inicio));
        if (corpo is Map) {
          final m = corpo['errorMessage'] ?? corpo['error'] ?? corpo['message'];
          if (m != null) return m.toString();
        }
      } catch (_) {}
      return null;
    }
    // `throw Exception('...')` com texto do próprio app ou do servidor.
    final legivel = texto.isNotEmpty &&
        texto.length <= 200 &&
        !texto.contains('<') &&
        !texto.startsWith('Erro HTTP') &&
        !RegExp(r'^(type |Null check|Bad state|RangeError|NoSuchMethodError|FormatException|Instance of)').hasMatch(texto);
    return legivel ? texto : null;
  }

  static String? _resumo(String texto) {
    if (texto.isEmpty) return null;
    final limpo = texto.replaceAll(RegExp(r'<[^>]*>'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    return limpo.length > 200 ? '${limpo.substring(0, 200)}…' : limpo;
  }
}

enum AppErrorTipo { servidorFora, semConexao, muitasTentativas, semAcesso, outro }
