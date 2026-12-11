import '../../core/constants/app_env.dart';
import '../../core/errors/app_exception.dart';
import '../../core/network/api_client.dart';
import '../models/playback_request.dart';
import '../services/backend_integration_contracts.dart';

/// Contrato abstrato responsável por resolver a fonte de vídeo reproduzível
/// para filmes, séries, episódios e canais.
abstract interface class MediaSourceRepository {
  Future<PlaybackRequest> preparePlayback(PlaybackRequest request);
}

/// Fonte de mídia para o modo de demonstração (`APP_ENV=demo`).
///
/// Reproduz exclusivamente vídeos públicos de demonstração autorizados,
/// validando a URL antes de entregar ao player.
class DemoMediaSource implements MediaSourceRepository {
  static const Set<String> _authorizedDemoHosts = {
    'commondatastorage.googleapis.com',
  };

  @override
  Future<PlaybackRequest> preparePlayback(PlaybackRequest request) async {
    final uri = Uri.tryParse(request.videoUrl);
    if (uri == null ||
        !uri.hasScheme ||
        uri.scheme != 'https' ||
        !_authorizedDemoHosts.contains(uri.host)) {
      throw const AppException(
        'Mídia não autorizada para reprodução no modo de demonstração.',
        code: 'DEMO_MEDIA_NOT_AUTHORIZED',
      );
    }
    return request;
  }
}

/// Estrutura preparada para futura integração com fornecedor autorizado
/// de conteúdo via backend próprio do ConectaPlay.
///
/// STATUS: PENDENTE DE DOCUMENTAÇÃO E AUTORIZAÇÃO.
/// Não possui endpoints, URLs, credenciais ou protocolos inventados.
class ProviderMediaSource
    implements MediaSourceRepository, AuthorizedMediaSourceContract {
  ProviderMediaSource(this._apiClient);

  final ApiClient _apiClient;

  @override
  Future<PlaybackRequest> preparePlayback(PlaybackRequest request) async {
    if (!_apiClient.isConfigured) {
      throw const AppException(
        'Integração com o fornecedor autorizado ainda não configurada.',
        code: 'PROVIDER_INTEGRATION_PENDING',
      );
    }

    throw const AppException(
      'Resolução de mídia do fornecedor pendente de documentação oficial.',
      code: 'PROVIDER_CONTRACT_PENDING',
    );
  }

  @override
  Future<PlaybackRequest> resolveAuthorizedPlayback({
    required String contentId,
    required String sessionToken,
  }) async {
    throw const AppException(
      'Contrato AuthorizedMediaSourceContract pendente de implementação após documentação oficial.',
      code: 'PROVIDER_CONTRACT_PENDING',
    );
  }
}

/// Seleciona a fonte de mídia conforme o ambiente ativo (`APP_ENV`).
MediaSourceRepository createMediaSourceRepository({ApiClient? apiClient}) {
  if (AppEnv.isDemo) {
    return DemoMediaSource();
  }
  return ProviderMediaSource(apiClient ?? ApiClient());
}
