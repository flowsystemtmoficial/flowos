import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';

// Medição do site, blog e lançamentos (servidor/src/imobgrowth/content.js).

class ImobTrackingIds {
  final String slug;
  final String gaId;
  final String pixelId;

  ImobTrackingIds.fromJson(Map<String, dynamic> j)
      : slug = '${j['slug'] ?? ''}',
        gaId = '${j['gaId'] ?? ''}',
        pixelId = '${j['pixelId'] ?? ''}';
}

class ImobPost {
  final String id;
  final String kind; // post | launch
  final String title;
  final String excerpt;
  final String body;
  final String coverUrl;
  final bool published;

  ImobPost.fromJson(Map<String, dynamic> j)
      : id = '${j['_id'] ?? j['id'] ?? ''}',
        kind = '${j['kind'] ?? 'post'}',
        title = '${j['title'] ?? ''}',
        excerpt = '${j['excerpt'] ?? ''}',
        body = '${j['body'] ?? ''}',
        coverUrl = '${j['coverUrl'] ?? ''}',
        published = j['published'] == true;
}

/// Banner de campanha, equipe no site e redirecionamentos do site antigo.
class ImobSiteExtras {
  final String bannerUrl;
  final String bannerLink;
  final bool teamOnSite;
  final String redirects; // uma linha por "antigo -> novo"

  ImobSiteExtras.fromJson(Map<String, dynamic> j)
      : bannerUrl = '${j['bannerUrl'] ?? ''}',
        bannerLink = '${j['bannerLink'] ?? ''}',
        teamOnSite = j['teamOnSite'] == true,
        redirects = '${j['redirects'] ?? ''}';
}

class ImobContentRepository {
  final ConvexClient _client;
  final String? tenantSlug;
  ImobContentRepository(this._client, this.tenantSlug);

  Map<String, dynamic> _args([Map<String, dynamic> data = const {}]) => {...data, 'tenantSlug': ?tenantSlug};

  Future<ImobTrackingIds> tracking() async =>
      ImobTrackingIds.fromJson(Map<String, dynamic>.from(await _client.query('imob:getTracking', _args()) as Map));

  Future<void> saveTracking(String gaId, String pixelId) =>
      _client.mutation('imob:saveTracking', _args({'gaId': gaId, 'pixelId': pixelId}));

  Future<ImobSiteExtras> siteExtras() async =>
      ImobSiteExtras.fromJson(Map<String, dynamic>.from(await _client.query('imob:getSiteExtras', _args()) as Map));

  Future<void> saveSiteExtras(Map<String, dynamic> extras) => _client.mutation('imob:saveSiteExtras', _args(extras));

  Future<List<ImobPost>> posts() async => [
        for (final e in (await _client.query('imob:listPosts', _args()) as List))
          ImobPost.fromJson(Map<String, dynamic>.from(e as Map)),
      ];

  Future<void> savePost(Map<String, dynamic> post) => _client.mutation('imob:savePost', _args(post));

  Future<void> deletePost(String id) => _client.mutation('imob:deletePost', _args({'id': id}));
}

final imobContentRepositoryProvider = Provider<ImobContentRepository>(
    (ref) => ImobContentRepository(ref.watch(convexClientProvider), ref.watch(imobActingTenantSlugProvider)));

final imobTrackingProvider =
    FutureProvider.autoDispose<ImobTrackingIds>((ref) => ref.watch(imobContentRepositoryProvider).tracking());

final imobSiteExtrasProvider =
    FutureProvider.autoDispose<ImobSiteExtras>((ref) => ref.watch(imobContentRepositoryProvider).siteExtras());

final imobPostsProvider = FutureProvider.autoDispose<List<ImobPost>>((ref) => ref.watch(imobContentRepositoryProvider).posts());
