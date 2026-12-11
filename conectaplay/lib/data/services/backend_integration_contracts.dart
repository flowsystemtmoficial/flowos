import '../models/playback_request.dart';
import '../models/user_session.dart';

/// Contratos de integração futura com o backend próprio do ConectaPlay
/// e com fornecedor autorizado de conteúdo.
///
/// STATUS: PENDENTE DE DOCUMENTAÇÃO E AUTORIZAÇÃO.
///
/// Diretrizes obrigatórias de arquitetura e segurança:
/// 1. A integração com a API de revenda Sigma deve ocorrer EXCLUSIVAMENTE
///    no backend (servidor), nunca no aplicativo Flutter.
/// 2. Nunca incluir `SIGMA_API_TOKEN` ou credenciais administrativas no APK.
/// 3. A API Sigma documentada cobre clientes, assinaturas, pacotes, conexões
///    e relatórios — NÃO fornece catálogo audiovisual nem URLs de reprodução.
/// 4. Não inventar endpoints, protocolos ou autenticação de fornecedores.
abstract interface class BackendAuthContract {
  /// Autentica usuário no backend próprio do ConectaPlay.
  /// Status: Pendente de definição de endpoint oficial.
  Future<UserSession> signIn({
    required String username,
    required String password,
  });

  /// Valida/renova sessão ativa junto ao backend próprio.
  /// Status: Pendente.
  Future<UserSession?> validateSession(String sessionToken);

  /// Encerra sessão no backend próprio.
  /// Status: Pendente.
  Future<void> signOut(String sessionToken);
}

abstract interface class SubscriptionContract {
  /// Consulta status da assinatura, vencimento e limite de conexões.
  /// No servidor, o backend próprio pode consultar a API Sigma.
  /// Status: Pendente.
  Future<SubscriptionInfo> fetchSubscription(String sessionToken);
}

abstract interface class AuthorizedMediaSourceContract {
  /// Resolve autorização e mídia reproduzível para um item de catálogo
  /// proveniente de fonte devidamente licenciada e autorizada.
  /// Status: Pendente de documentação e autorização do fornecedor.
  Future<PlaybackRequest> resolveAuthorizedPlayback({
    required String contentId,
    required String sessionToken,
  });
}
