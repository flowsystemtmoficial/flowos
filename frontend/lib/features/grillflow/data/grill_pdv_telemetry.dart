import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/core/network/convex_client.dart';
import 'package:flow_os/features/grillflow/data/grill_desktop_versions.dart';
import 'package:flow_os/features/grillflow/data/grill_restaurants.dart';

/// Telemetria do PDV desktop vista pelo Triforce (Growth Restaurante PDV).
/// Vem de `grill:adminPdvOverview` (só admin da plataforma); PCs e erros chegam do próprio PDV.

DateTime? _date(Object? v) =>
    v == null ? null : DateTime.tryParse('$v')?.toLocal();
int _int(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;

class PdvDevice {
  final String orgSlug;
  final String deviceId;
  final String? appVersion;
  final String? machineName;
  final String? os;
  final DateTime? firstSeen;
  final DateTime? lastSeen;

  const PdvDevice({
    required this.orgSlug,
    required this.deviceId,
    this.appVersion,
    this.machineName,
    this.os,
    this.firstSeen,
    this.lastSeen,
  });

  /// Abriu o app nas últimas 24 h.
  bool get online =>
      lastSeen != null &&
      DateTime.now().difference(lastSeen!) < const Duration(hours: 24);

  factory PdvDevice.fromJson(Map<String, dynamic> j) => PdvDevice(
    orgSlug: '${j['orgSlug'] ?? ''}',
    deviceId: '${j['deviceId'] ?? ''}',
    appVersion: j['appVersion'] as String?,
    machineName: j['machineName'] as String?,
    os: j['os'] as String?,
    firstSeen: _date(j['firstSeen']),
    lastSeen: _date(j['lastSeen']),
  );
}

class PdvErrorDay {
  final String day;
  final int error;
  final int warn;
  const PdvErrorDay(this.day, this.error, this.warn);

  factory PdvErrorDay.fromJson(Map<String, dynamic> j) =>
      PdvErrorDay('${j['day'] ?? ''}', _int(j['error']), _int(j['warn']));
}

class PdvTopError {
  final String signature;
  final String source;
  final String message;
  final String level;
  final int count;
  final int orgs;
  final DateTime? firstSeen;
  final DateTime? lastSeen;
  final String? lastVersion;

  const PdvTopError({
    required this.signature,
    required this.source,
    required this.message,
    required this.level,
    required this.count,
    required this.orgs,
    this.firstSeen,
    this.lastSeen,
    this.lastVersion,
  });

  factory PdvTopError.fromJson(Map<String, dynamic> j) => PdvTopError(
    signature: '${j['signature'] ?? ''}',
    source: '${j['source'] ?? ''}',
    message: '${j['message'] ?? ''}',
    level: '${j['level'] ?? 'ERROR'}',
    count: _int(j['count']),
    orgs: _int(j['orgs']),
    firstSeen: _date(j['firstSeen']),
    lastSeen: _date(j['lastSeen']),
    lastVersion: j['lastVersion'] as String?,
  );
}

class PdvErrorLog {
  final String id;
  final String orgSlug;
  final String? deviceId;
  final String? appVersion;
  final String level;
  final String source;
  final String message;
  final String? stack;
  final DateTime? occurredAt;

  const PdvErrorLog({
    required this.id,
    required this.orgSlug,
    required this.level,
    required this.source,
    required this.message,
    this.deviceId,
    this.appVersion,
    this.stack,
    this.occurredAt,
  });

  bool get isError => level == 'ERROR';

  factory PdvErrorLog.fromJson(Map<String, dynamic> j) => PdvErrorLog(
    id: '${j['id'] ?? ''}',
    orgSlug: '${j['orgSlug'] ?? ''}',
    deviceId: j['deviceId'] as String?,
    appVersion: j['appVersion'] as String?,
    level: '${j['level'] ?? 'ERROR'}',
    source: '${j['source'] ?? ''}',
    message: '${j['message'] ?? ''}',
    stack: j['stack'] as String?,
    occurredAt: _date(j['occurredAt']),
  );
}

class PdvOrgStat {
  final String orgSlug;
  final int devices;
  final int online;
  final List<String> versions;
  final DateTime? lastSeen;
  final int errors24h;

  const PdvOrgStat({
    required this.orgSlug,
    this.devices = 0,
    this.online = 0,
    this.versions = const [],
    this.lastSeen,
    this.errors24h = 0,
  });

  factory PdvOrgStat.fromJson(Map<String, dynamic> j) => PdvOrgStat(
    orgSlug: '${j['orgSlug'] ?? ''}',
    devices: _int(j['devices']),
    online: _int(j['online']),
    versions: [for (final v in (j['versions'] as List? ?? const [])) '$v'],
    lastSeen: _date(j['lastSeen']),
    errors24h: _int(j['errors24h']),
  );
}

class PdvOverview {
  final List<PdvDevice> devices;
  final int online24h;
  final Map<String, int> byVersion;
  final int errors24h;
  final int warns24h;
  final List<PdvErrorDay> byDay;
  final List<PdvTopError> top;
  final List<PdvErrorLog> recent;
  final List<PdvOrgStat> perOrg;

  const PdvOverview({
    this.devices = const [],
    this.online24h = 0,
    this.byVersion = const {},
    this.errors24h = 0,
    this.warns24h = 0,
    this.byDay = const [],
    this.top = const [],
    this.recent = const [],
    this.perOrg = const [],
  });

  bool get hasData => devices.isNotEmpty || recent.isNotEmpty;

  PdvOrgStat? statOf(String slug) {
    for (final s in perOrg) {
      if (s.orgSlug == slug) return s;
    }
    return null;
  }

  List<PdvDevice> devicesOf(String slug) => [
    for (final d in devices)
      if (d.orgSlug == slug) d,
  ];

  factory PdvOverview.fromJson(Map<String, dynamic> j) {
    Map<String, dynamic> map(Object? v) =>
        Map<String, dynamic>.from((v as Map?) ?? const {});
    List<Map<String, dynamic>> list(Object? v) => [
      for (final e in (v as List? ?? const []))
        Map<String, dynamic>.from(e as Map),
    ];
    final dev = map(j['devices']);
    final err = map(j['errors']);
    return PdvOverview(
      devices: [for (final e in list(dev['list'])) PdvDevice.fromJson(e)],
      online24h: _int(dev['online24h']),
      byVersion: {
        for (final e in list(dev['byVersion']))
          '${e['version']}': _int(e['count']),
      },
      errors24h: _int(err['errors24h']),
      warns24h: _int(err['warns24h']),
      byDay: [for (final e in list(err['byDay'])) PdvErrorDay.fromJson(e)],
      top: [for (final e in list(err['top'])) PdvTopError.fromJson(e)],
      recent: [for (final e in list(err['recent'])) PdvErrorLog.fromJson(e)],
      perOrg: [for (final e in list(j['perOrg'])) PdvOrgStat.fromJson(e)],
    );
  }
}

final pdvOverviewProvider = FutureProvider.autoDispose<PdvOverview>((
  ref,
) async {
  final res = await ref.watch(convexClientProvider).query(
    'grill:adminPdvOverview',
    {'limit': 200},
  );
  return PdvOverview.fromJson(
    Map<String, dynamic>.from((res as Map?) ?? const {}),
  );
});

// ─── Análises (puras, testáveis) ─────────────────────────────────────────────

/// Situação da versão do PDV de um restaurante.
enum PdvAdoption {
  /// Todos os PCs que reportaram estão na versão publicada (ou mais nova).
  updated('Atualizado'),

  /// Algum PC está numa versão menor que a publicada.
  outdated('Defasado'),

  /// Há versão publicada, mas nenhum PC reportou (PDV antigo, sem telemetria, ou ainda não instalado).
  noTelemetry('Sem telemetria'),

  /// Nada publicado para o restaurante.
  noFeed('Sem versão');

  final String label;
  const PdvAdoption(this.label);
}

class PdvRestaurantRow {
  final GrillRestaurant restaurant;
  final DesktopFeed? feed;
  final List<PdvDevice> devices;
  final PdvOrgStat? stat;
  final PdvAdoption adoption;

  const PdvRestaurantRow({
    required this.restaurant,
    required this.feed,
    required this.devices,
    required this.stat,
    required this.adoption,
  });

  String? get published => feed?.version;
  int get errors24h => stat?.errors24h ?? 0;
  DateTime? get lastSeen => stat?.lastSeen;

  /// Menor versão instalada entre os PCs (a que limita a atualização).
  String? get oldestInstalled {
    String? best;
    for (final d in devices) {
      final v = d.appVersion;
      if (v == null) continue;
      if (best == null || compareDesktopVersions(v, best) < 0) best = v;
    }
    return best;
  }

  /// Motivos de atenção: sem vender, PC defasado, erros altos, feed quebrado.
  List<String> get risks => [
    if (restaurant.isIdle) 'sem vendas em 30 dias',
    if (adoption == PdvAdoption.outdated) 'PC com versão defasada',
    if (errors24h >= 5) '$errors24h erros em 24 h',
    if (feed?.broken ?? false) 'feed incompleto',
  ];
}

PdvAdoption classifyAdoption({
  required String? published,
  required List<PdvDevice> devices,
}) {
  if (published == null) return PdvAdoption.noFeed;
  final versions = [
    for (final d in devices)
      if (d.appVersion != null) d.appVersion!,
  ];
  if (versions.isEmpty) return PdvAdoption.noTelemetry;
  final behind = versions.any((v) => compareDesktopVersions(v, published) < 0);
  return behind ? PdvAdoption.outdated : PdvAdoption.updated;
}

List<PdvRestaurantRow> buildPdvRows({
  required List<GrillRestaurant> restaurants,
  required Map<String, DesktopFeed> feeds,
  required PdvOverview overview,
}) {
  return [
    for (final r in restaurants)
      () {
        final devices = overview.devicesOf(r.slug);
        final feed = feeds[r.slug];
        return PdvRestaurantRow(
          restaurant: r,
          feed: feed,
          devices: devices,
          stat: overview.statOf(r.slug),
          adoption: classifyAdoption(
            published: feed?.version,
            devices: devices,
          ),
        );
      }(),
  ];
}

/// Maior versão publicada entre os restaurantes ("versão atual do PDV").
String? latestPdvVersion(Iterable<DesktopFeed> feeds) {
  String? best;
  for (final f in feeds) {
    final v = f.version;
    if (v == null) continue;
    if (best == null || compareDesktopVersions(v, best) > 0) best = v;
  }
  return best;
}

enum PdvHealth { good, attention, critical }

/// Semáforo do topo: crítico com feed quebrado, build falhando ou muitos erros; atenção com PC defasado ou erros.
PdvHealth pdvHealth({
  required List<PdvRestaurantRow> rows,
  required PdvOverview overview,
  required List<DesktopBuild> builds,
}) {
  final latestByRestaurant = <String, DesktopBuild>{};
  for (final b in builds) {
    final cur = latestByRestaurant[b.slug];
    if (cur == null ||
        (b.createdAt ?? DateTime(0)).isAfter(cur.createdAt ?? DateTime(0)))
      latestByRestaurant[b.slug] = b;
  }
  final buildFailing = latestByRestaurant.values.any(
    (b) => b.state == 'falhou',
  );
  final broken = rows.any((r) => r.feed?.broken ?? false);
  if (broken || buildFailing || overview.errors24h >= 20)
    return PdvHealth.critical;
  if (rows.any((r) => r.adoption == PdvAdoption.outdated) ||
      overview.errors24h > 0)
    return PdvHealth.attention;
  return PdvHealth.good;
}
