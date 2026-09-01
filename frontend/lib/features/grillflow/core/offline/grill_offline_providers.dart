import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../presentation/providers/grill_pdv_provider.dart';
import 'grill_sync_engine.dart';

final grillOfflineOrgBootstrapProvider = FutureProvider<void>((ref) async {
  final orgSlug = await ref.watch(grillOrgSlugProvider.future);
  if (orgSlug == null) return;
  final db = await ref.watch(grillLocalDatabaseProvider.future);
  await cacheOrgSlugForOffline(db, orgSlug);
  final engine = await ref.watch(grillSyncEngineProvider.future);
  engine?.start(orgSlug);
  await engine?.seedFromServer(orgSlug);
});
