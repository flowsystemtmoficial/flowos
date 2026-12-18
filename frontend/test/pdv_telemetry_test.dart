import 'package:flutter_test/flutter_test.dart';

import 'package:flow_os/features/grillflow/data/grill_desktop_versions.dart';
import 'package:flow_os/features/grillflow/data/grill_pdv_telemetry.dart';
import 'package:flow_os/features/grillflow/data/grill_restaurants.dart';

PdvDevice dev(String org, String? v, {String id = 'pc'}) => PdvDevice(orgSlug: org, deviceId: '$org-$id', appVersion: v);

void main() {
  test('classifyAdoption: atualizado, defasado, sem telemetria e sem versão', () {
    expect(classifyAdoption(published: null, devices: [dev('a', '1.0.0')]), PdvAdoption.noFeed);
    expect(classifyAdoption(published: '1.2.0', devices: const []), PdvAdoption.noTelemetry);
    expect(classifyAdoption(published: '1.2.0', devices: [dev('a', null)]), PdvAdoption.noTelemetry);
    expect(classifyAdoption(published: '1.2.0', devices: [dev('a', '1.2.0'), dev('a', '1.10.0', id: '2')]), PdvAdoption.updated);
    expect(classifyAdoption(published: '1.2.0', devices: [dev('a', '1.2.0'), dev('a', '1.1.9', id: '2')]), PdvAdoption.outdated);
    // 1.10.0 > 1.9.0: comparação numérica, não de texto.
    expect(classifyAdoption(published: '1.10.0', devices: [dev('a', '1.9.0')]), PdvAdoption.outdated);
  });

  test('PdvOverview lê o JSON do servidor e agrupa por restaurante', () {
    final o = PdvOverview.fromJson({
      'devices': {
        'total': 2,
        'online24h': 1,
        'byVersion': [
          {'version': '1.0.2', 'count': 1},
          {'version': '1.0.1', 'count': 1},
        ],
        'list': [
          {'orgSlug': 'braga', 'deviceId': 'pc1', 'appVersion': '1.0.2', 'lastSeen': DateTime.now().toIso8601String()},
          {'orgSlug': 'braga', 'deviceId': 'pc2', 'appVersion': '1.0.1', 'lastSeen': '2020-01-01T00:00:00Z'},
        ],
      },
      'errors': {
        'errors24h': 3,
        'warns24h': 1,
        'byDay': [
          {'day': '2026-12-17', 'error': 2, 'warn': 0},
        ],
        'top': [
          {'signature': 's', 'source': 'Sync', 'message': 'falhou', 'level': 'ERROR', 'count': 4, 'orgs': 1},
        ],
        'recent': [
          {'id': '9', 'orgSlug': 'braga', 'level': 'WARN', 'source': 'Print', 'message': 'sem papel'},
        ],
      },
      'perOrg': [
        {'orgSlug': 'braga', 'devices': 2, 'online': 1, 'versions': ['1.0.1', '1.0.2'], 'errors24h': 3},
      ],
    });
    expect(o.hasData, isTrue);
    expect(o.devicesOf('braga'), hasLength(2));
    expect(o.devicesOf('x'), isEmpty);
    expect(o.devices.first.online, isTrue);
    expect(o.devices.last.online, isFalse);
    expect(o.statOf('braga')?.errors24h, 3);
    expect(o.recent.single.isError, isFalse);
    expect(const PdvOverview().hasData, isFalse);
  });

  test('buildPdvRows, riscos e saúde', () {
    const braga = GrillRestaurant(slug: 'braga', name: 'Braga', sales30d: 10);
    const parado = GrillRestaurant(slug: 'parado', name: 'Parado', sales30d: 0);
    final feeds = {
      'braga': const DesktopFeed(slug: 'braga', version: '1.2.0'),
      'parado': const DesktopFeed(slug: 'parado', version: '1.2.0', broken: true),
    };
    final overview = PdvOverview(
      devices: [dev('braga', '1.1.0')],
      errors24h: 0,
      perOrg: const [PdvOrgStat(orgSlug: 'braga', devices: 1, errors24h: 6)],
    );
    final rows = buildPdvRows(restaurants: [braga, parado], feeds: feeds, overview: overview);

    expect(rows[0].adoption, PdvAdoption.outdated);
    expect(rows[0].oldestInstalled, '1.1.0');
    expect(rows[0].risks, containsAll(['PC com versão defasada', '6 erros em 24 h']));
    expect(rows[1].adoption, PdvAdoption.noTelemetry);
    expect(rows[1].risks, containsAll(['sem vendas em 30 dias', 'feed incompleto']));

    expect(pdvHealth(rows: rows, overview: overview, builds: const []), PdvHealth.critical, reason: 'feed quebrado');
    expect(pdvHealth(rows: [rows[0]], overview: overview, builds: const []), PdvHealth.attention);
    final ok = buildPdvRows(
      restaurants: [braga],
      feeds: feeds,
      overview: PdvOverview(devices: [dev('braga', '1.2.0')]),
    );
    expect(pdvHealth(rows: ok, overview: const PdvOverview(), builds: const []), PdvHealth.good);
    expect(
      pdvHealth(rows: ok, overview: const PdvOverview(), builds: [DesktopBuild(id: 1, slug: 'braga', version: '1.2.1', publish: false, state: 'falhou', createdAt: DateTime.now())]),
      PdvHealth.critical,
    );
  });

  test('latestPdvVersion usa comparação numérica', () {
    expect(
      latestPdvVersion(const [DesktopFeed(slug: 'a', version: '1.9.0'), DesktopFeed(slug: 'b', version: '1.10.0'), DesktopFeed(slug: 'c')]),
      '1.10.0',
    );
    expect(latestPdvVersion(const []), isNull);
  });
}
