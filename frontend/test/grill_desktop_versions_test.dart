import 'package:flutter_test/flutter_test.dart';
import 'package:flow_os/features/grillflow/data/grill_desktop_versions.dart';

const _full = 'com.fgaos.grillflow.braga-1.0.6-full.nupkg';

void main() {
  test('compareDesktopVersions compara numericamente', () {
    expect(compareDesktopVersions('1.0.10', '1.0.9'), 1);
    expect(compareDesktopVersions('1.0.5', '1.0.5'), 0);
    expect(compareDesktopVersions('1.2.0', '1.10.0'), -1);
  });

  test('plano válido: pacote primeiro, manifestos por último', () {
    final p = planDesktopUpload(
      slug: 'braga',
      currentVersion: '1.0.5',
      fileNames: ['RELEASES', 'releases.win.json', 'assets.win.json', _full],
    );
    expect(p.ok, isTrue);
    expect(p.version, '1.0.6');
    expect(p.order, [_full, 'assets.win.json', 'releases.win.json', 'RELEASES']);
    expect(p.warnings, isEmpty);
  });

  test('recusa pacote de outro restaurante', () {
    final p = planDesktopUpload(slug: 'outro', fileNames: [_full, 'releases.win.json']);
    expect(p.ok, isFalse);
    expect(p.errors.single, contains('não é do restaurante "outro"'));
  });

  test('recusa Setup.exe e exige pacote completo e manifesto', () {
    final p = planDesktopUpload(slug: 'braga', fileNames: ['GrillFlow-braga-Setup.exe']);
    expect(p.ok, isFalse);
    expect(p.errors.length, greaterThanOrEqualTo(3));
  });

  test('avisa versão igual ou menor que a publicada', () {
    final igual = planDesktopUpload(slug: 'braga', currentVersion: '1.0.6', fileNames: [_full, 'RELEASES']);
    expect(igual.ok, isTrue);
    expect(igual.warnings.single, contains('já está publicada'));

    final menor = planDesktopUpload(slug: 'braga', currentVersion: '1.0.9', fileNames: [_full, 'RELEASES']);
    expect(menor.warnings.single, contains('MENOR'));
  });

  test('recusa duas versões completas de uma vez', () {
    final p = planDesktopUpload(
      slug: 'braga',
      fileNames: [_full, 'com.fgaos.grillflow.braga-1.0.7-full.nupkg', 'RELEASES'],
    );
    expect(p.ok, isFalse);
    expect(p.errors.single, contains('mais de uma versão'));
  });

  test('aceita pacote delta junto com o completo', () {
    final p = planDesktopUpload(
      slug: 'braga',
      fileNames: [_full, 'com.fgaos.grillflow.braga-1.0.6-delta.nupkg', 'releases.win.json'],
    );
    expect(p.ok, isTrue);
    expect(p.order.length, 3);
  });

  test('DesktopFeed.fromJson lê o resumo do servidor', () {
    final f = DesktopFeed.fromJson({
      'slug': 'braga',
      'version': '1.0.6',
      'publishedAt': '2026-12-18T10:00:00.000Z',
      'bytes': 100,
      'broken': false,
      'history': [
        {'version': '1.0.6', 'bytes': 100, 'present': true},
        {'version': '1.0.5', 'bytes': 90, 'present': false},
      ],
    });
    expect(f.version, '1.0.6');
    expect(f.history.length, 2);
    expect(f.history[1].present, isFalse);
  });

  test('suggestNextDesktopVersion: patch seguinte ao maior conhecido', () {
    expect(suggestNextDesktopVersion(), '1.0.0');
    expect(suggestNextDesktopVersion(published: '1.0.5'), '1.0.6');
    expect(suggestNextDesktopVersion(published: '1.0.9'), '1.0.10');
    // um build recente já passou da publicada: sugere depois dele
    expect(suggestNextDesktopVersion(published: '1.0.5', recentBuilds: ['1.0.6', '1.0.4']), '1.0.7');
    expect(suggestNextDesktopVersion(published: 'lixo', recentBuilds: ['x']), '1.0.0');
  });

  test('DesktopBuild e DesktopBuildsInfo', () {
    final b = DesktopBuild.fromJson({
      'id': 7,
      'slug': 'braga',
      'version': '1.0.6',
      'publish': true,
      'state': 'rodando',
      'url': 'https://github.com/x/y/actions/runs/7',
      'createdAt': '2026-12-18T10:00:00Z',
    });
    expect(b.active, isTrue);
    expect(b.publish, isTrue);
    final info = DesktopBuildsInfo(configured: true, runs: [
      b,
      DesktopBuild.fromJson({'id': 6, 'slug': 'outro', 'version': '1.0.0', 'publish': false, 'state': 'sucesso'}),
    ]);
    expect(info.hasActive, isTrue);
    expect(info.isBuilding('braga'), isTrue);
    expect(info.isBuilding('outro'), isFalse);
    expect(const DesktopBuildsInfo().configured, isFalse);
  });

  test('DesktopFeed lê o instalador e monta o endereço de download', () {
    final f = DesktopFeed.fromJson({
      'slug': 'braga',
      'version': '1.0.8',
      'installer': {
        'name': 'GrillFlow-braga-1.0.8-Setup.exe',
        'version': '1.0.8',
        'bytes': 85000000,
        'publishedAt': '2026-12-18T15:00:00Z',
        'url': '/desktop/grillflow-setup/braga/GrillFlow-braga-1.0.8-Setup.exe',
      },
    });
    expect(f.installer?.version, '1.0.8');
    expect(
      DesktopReleasesApi('https://api.fgaos.com.br', () => null).installerUri(f.installer!).toString(),
      'https://api.fgaos.com.br/desktop/grillflow-setup/braga/GrillFlow-braga-1.0.8-Setup.exe',
    );
    expect(DesktopFeed.fromJson({'slug': 'x'}).installer, isNull);
  });
}
