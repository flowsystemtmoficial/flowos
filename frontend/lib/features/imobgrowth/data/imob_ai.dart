import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';

// IA do ImobGrowth (servidor/src/imobgrowth/ai.js).

class ImobAiStatus {
  final bool assistantEnabled;
  final bool assistantAvailable;
  final int used;
  final int limit;

  ImobAiStatus.fromJson(Map<String, dynamic> j)
      : assistantEnabled = j['assistantEnabled'] == true,
        assistantAvailable = j['assistantAvailable'] == true,
        used = (j['used'] as num?)?.toInt() ?? 0,
        limit = (j['limit'] as num?)?.toInt() ?? 0;
}

class ImobSuggestion {
  final ImobProperty property;
  final List<String> reasons;

  ImobSuggestion.fromJson(Map<String, dynamic> j)
      : property = ImobProperty.fromJson(j),
        reasons = [for (final r in (j['reasons'] as List? ?? const [])) '$r'];
}

class ImobAiRepository {
  final ConvexClient _client;
  final String? tenantSlug;
  ImobAiRepository(this._client, this.tenantSlug);

  Map<String, dynamic> _args([Map<String, dynamic> data = const {}]) => {...data, 'tenantSlug': ?tenantSlug};

  Future<ImobAiStatus> status() async =>
      ImobAiStatus.fromJson(Map<String, dynamic>.from(await _client.query('imob:getAi', _args()) as Map));

  Future<void> setAssistant(bool enabled) => _client.mutation('imob:setAiAssistant', _args({'enabled': enabled}));

  Future<String> describe(Map<String, dynamic> property) async =>
      '${(await _client.mutation('imob:generateDescription', _args(property)) as Map)['description']}';

  Future<List<ImobSuggestion>> suggestions(String leadId) async => [
        for (final e in (await _client.query('imob:suggestProperties', _args({'leadId': leadId})) as List))
          ImobSuggestion.fromJson(Map<String, dynamic>.from(e as Map)),
      ];
}

final imobAiRepositoryProvider =
    Provider<ImobAiRepository>((ref) => ImobAiRepository(ref.watch(convexClientProvider), ref.watch(imobActingTenantSlugProvider)));

final imobAiStatusProvider = FutureProvider.autoDispose<ImobAiStatus>((ref) => ref.watch(imobAiRepositoryProvider).status());

final imobSuggestionsProvider = FutureProvider.autoDispose.family<List<ImobSuggestion>, String>(
    (ref, leadId) => ref.watch(imobAiRepositoryProvider).suggestions(leadId));
