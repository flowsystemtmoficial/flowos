import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';

// IA do ImobGrowth (servidor/src/imobgrowth/ai.js).

class ImobAiStatus {
  final bool assistantEnabled;
  final bool assistantAvailable;
  final bool outreachEnabled;
  final bool inPlan;
  final int used;
  final int limit;

  ImobAiStatus.fromJson(Map<String, dynamic> j)
      : assistantEnabled = j['assistantEnabled'] == true,
        assistantAvailable = j['assistantAvailable'] == true,
        outreachEnabled = j['outreachEnabled'] == true,
        inPlan = j['inPlan'] == true,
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

  Future<void> setOutreach(bool enabled) => _client.mutation('imob:setAiOutreach', _args({'enabled': enabled}));

  /// `channel`: `instagram` devolve `caption`; `blog` devolve `title`, `excerpt` e `body`.
  Future<Map<String, dynamic>> post(String propertyId, String channel) async => Map<String, dynamic>.from(
      await _client.mutation('imob:generatePost', _args({'propertyId': propertyId, 'channel': channel})) as Map);

  Future<Map<String, dynamic>> parseProperty({String? text, String? fileBase64, String? mimeType}) async {
    final res = await _client.mutation(
        'imob:parseProperty', _args({'text': ?text, 'fileBase64': ?fileBase64, 'mimeType': ?mimeType})) as Map;
    return Map<String, dynamic>.from(res['fields'] as Map);
  }

  Future<bool> mcpActive() async => ((await _client.query('imob:getMcp', _args())) as Map)['active'] == true;

  /// Caminho do conector, mostrado uma única vez.
  Future<String> createMcp() async => '${((await _client.mutation('imob:createMcpToken', _args())) as Map)['path']}';

  Future<void> revokeMcp() => _client.mutation('imob:revokeMcpToken', _args());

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

final imobMcpProvider = FutureProvider.autoDispose<bool>((ref) => ref.watch(imobAiRepositoryProvider).mcpActive());

final imobSuggestionsProvider = FutureProvider.autoDispose.family<List<ImobSuggestion>, String>(
    (ref, leadId) => ref.watch(imobAiRepositoryProvider).suggestions(leadId));
