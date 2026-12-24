import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';

// Página do cliente: seleção de imóveis por atendimento (servidor/src/imobgrowth/selections.js).

const kImobReactions = {
  'interest': 'Gostou',
  'info': 'Quer mais informações',
  'visit': 'Quer visitar',
  'discard': 'Não faz sentido',
};

class ImobSelectionItem {
  final String propertyId;
  final String title;
  final String? reaction;

  /// Falso quando o imóvel foi ocultado ou alugado e sumiu da página.
  final bool visible;

  ImobSelectionItem.fromJson(Map<String, dynamic> j)
      : propertyId = '${j['propertyId']}',
        title = '${j['title'] ?? ''}',
        reaction = j['reaction'] as String?,
        visible = j['visible'] != false;
}

class ImobSelection {
  final String token;
  final String message;
  final bool viewed;
  final List<ImobSelectionItem> items;

  ImobSelection.fromJson(Map<String, dynamic> j)
      : token = '${j['token']}',
        message = '${j['message'] ?? ''}',
        viewed = j['lastViewedAt'] != null,
        items = [
          for (final e in (j['items'] as List? ?? const [])) ImobSelectionItem.fromJson(Map<String, dynamic>.from(e as Map)),
        ];
}

class ImobSelectionRepository {
  final ConvexClient _client;
  final String? tenantSlug;
  ImobSelectionRepository(this._client, this.tenantSlug);

  Map<String, dynamic> _args(String leadId, [Map<String, dynamic> data = const {}]) =>
      {...data, 'leadId': leadId, 'tenantSlug': ?tenantSlug};

  Future<ImobSelection?> get(String leadId) async {
    final res = await _client.query('imob:getSelection', _args(leadId));
    return res is Map ? ImobSelection.fromJson(Map<String, dynamic>.from(res)) : null;
  }

  Future<void> save(String leadId, List<String> propertyIds, String message) =>
      _client.mutation('imob:saveSelection', _args(leadId, {'propertyIds': propertyIds, 'message': message}));

  Future<void> revoke(String leadId) => _client.mutation('imob:revokeSelection', _args(leadId));
}

final imobSelectionRepositoryProvider = Provider<ImobSelectionRepository>(
    (ref) => ImobSelectionRepository(ref.watch(convexClientProvider), ref.watch(imobActingTenantSlugProvider)));

final imobSelectionProvider = FutureProvider.autoDispose.family<ImobSelection?, String>((ref, leadId) {
  // Recarrega junto com a ficha, para as respostas do cliente aparecerem.
  ref.watch(imobLeadDetailProvider(leadId));
  return ref.watch(imobSelectionRepositoryProvider).get(leadId);
});
