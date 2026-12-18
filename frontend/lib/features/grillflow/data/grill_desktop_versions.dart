import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'package:flow_os/core/auth/auth_service.dart';
import 'package:flow_os/core/network/convex_client.dart';

/// Feed de atualização do GrillFlow Desktop (PDV Windows) de um restaurante.
/// Vem de `GET /api/grillflow/desktop` (só `flowos_admin`).
class DesktopFeed {
  final String slug;

  /// Maior versão completa publicada. Nulo = nada publicado.
  final String? version;
  final DateTime? publishedAt;
  final int bytes;

  /// O manifesto aponta para um pacote que não está na pasta (upload interrompido).
  final bool broken;
  final List<DesktopFeedVersion> history;

  /// Setup.exe mais novo enviado pela Action (para a primeira instalação). Nulo = nenhum.
  final DesktopInstaller? installer;

  const DesktopFeed({
    required this.slug,
    this.version,
    this.publishedAt,
    this.bytes = 0,
    this.broken = false,
    this.history = const [],
    this.installer,
  });

  factory DesktopFeed.fromJson(Map<String, dynamic> j) => DesktopFeed(
        slug: '${j['slug'] ?? ''}',
        version: j['version'] as String?,
        publishedAt: DateTime.tryParse('${j['publishedAt'] ?? ''}')?.toLocal(),
        bytes: (j['bytes'] as num?)?.toInt() ?? 0,
        broken: j['broken'] == true,
        history: [
          for (final h in (j['history'] as List? ?? const []))
            DesktopFeedVersion.fromJson(Map<String, dynamic>.from(h as Map)),
        ],
        installer: j['installer'] is Map ? DesktopInstaller.fromJson(Map<String, dynamic>.from(j['installer'] as Map)) : null,
      );
}

class DesktopInstaller {
  final String name;
  final String version;
  final int bytes;
  final DateTime? publishedAt;

  /// Caminho público no servidor (ex.: `/desktop/grillflow-setup/braga/GrillFlow-braga-1.0.8-Setup.exe`).
  final String url;

  const DesktopInstaller({required this.name, required this.version, required this.url, this.bytes = 0, this.publishedAt});

  factory DesktopInstaller.fromJson(Map<String, dynamic> j) => DesktopInstaller(
        name: '${j['name'] ?? ''}',
        version: '${j['version'] ?? ''}',
        url: '${j['url'] ?? ''}',
        bytes: (j['bytes'] as num?)?.toInt() ?? 0,
        publishedAt: DateTime.tryParse('${j['publishedAt'] ?? ''}')?.toLocal(),
      );
}

class DesktopFeedVersion {
  final String version;
  final DateTime? publishedAt;
  final int bytes;
  final bool present;

  const DesktopFeedVersion({required this.version, this.publishedAt, this.bytes = 0, this.present = true});

  factory DesktopFeedVersion.fromJson(Map<String, dynamic> j) => DesktopFeedVersion(
        version: '${j['version'] ?? ''}',
        publishedAt: DateTime.tryParse('${j['publishedAt'] ?? ''}')?.toLocal(),
        bytes: (j['bytes'] as num?)?.toInt() ?? 0,
        present: j['present'] != false,
      );
}

/// Build do PDV na GitHub Action disparado pelo painel.
class DesktopBuild {
  final int id;
  final String slug;
  final String version;

  /// A própria Action publicou (ou vai publicar) o feed.
  final bool publish;

  /// na_fila | rodando | sucesso | falhou | cancelado
  final String state;
  final String? url;
  final DateTime? createdAt;

  const DesktopBuild({
    required this.id,
    required this.slug,
    required this.version,
    required this.publish,
    required this.state,
    this.url,
    this.createdAt,
  });

  bool get active => state == 'na_fila' || state == 'rodando';

  factory DesktopBuild.fromJson(Map<String, dynamic> j) => DesktopBuild(
        id: (j['id'] as num?)?.toInt() ?? 0,
        slug: '${j['slug'] ?? ''}',
        version: '${j['version'] ?? ''}',
        publish: j['publish'] == true,
        state: '${j['state'] ?? 'falhou'}',
        url: j['url'] as String?,
        createdAt: DateTime.tryParse('${j['createdAt'] ?? ''}')?.toLocal(),
      );
}

class DesktopBuildsInfo {
  /// O servidor tem o token do GitHub para disparar builds.
  final bool configured;
  final List<DesktopBuild> runs;
  const DesktopBuildsInfo({this.configured = false, this.runs = const []});

  bool get hasActive => runs.any((r) => r.active);
  bool isBuilding(String slug) => runs.any((r) => r.slug == slug && r.active);
}

/// Próxima versão sugerida: o patch seguinte ao maior entre a publicada e a do último build.
/// Sem nenhuma versão conhecida, `1.0.0`.
String suggestNextDesktopVersion({String? published, Iterable<String> recentBuilds = const []}) {
  String? best;
  for (final v in [?published, ...recentBuilds]) {
    if (!RegExp(r'^\d+\.\d+\.\d+$').hasMatch(v)) continue;
    if (best == null || compareDesktopVersions(v, best) > 0) best = v;
  }
  if (best == null) return '1.0.0';
  final p = best.split('.').map(int.parse).toList();
  return '${p[0]}.${p[1]}.${p[2] + 1}';
}

/// Compara versões `x.y.z` numericamente (ignora sufixo de pré-release). -1, 0 ou 1.
int compareDesktopVersions(String a, String b) {
  List<int> parts(String v) {
    final core = v.split(RegExp(r'[-+]')).first.split('.');
    return [for (var i = 0; i < 3; i++) i < core.length ? (int.tryParse(core[i]) ?? 0) : 0];
  }

  final pa = parts(a), pb = parts(b);
  for (var i = 0; i < 3; i++) {
    if (pa[i] != pb[i]) return pa[i] < pb[i] ? -1 : 1;
  }
  return 0;
}

final _pkgName = RegExp(r'^(.+)-(\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)?)-(full|delta)\.nupkg$', caseSensitive: false);

bool _isManifest(String n) => n == 'RELEASES' || n == 'releases.win.json' || n == 'assets.win.json';

/// Resultado da conferência dos arquivos escolhidos antes de subir para o feed.
class DesktopUploadPlan {
  /// Versão do pacote completo escolhido (ex.: `1.0.6`). Nulo se os arquivos são inválidos.
  final String? version;

  /// Nomes na ordem de envio: pacotes primeiro, manifestos por último.
  final List<String> order;

  /// Impedem o envio.
  final List<String> errors;

  /// Pedem confirmação (ex.: versão menor ou igual à publicada).
  final List<String> warnings;

  const DesktopUploadPlan({this.version, this.order = const [], this.errors = const [], this.warnings = const []});

  bool get ok => errors.isEmpty && version != null;
}

/// Confere os arquivos de `releases\<slug>\` escolhidos para o restaurante [slug].
/// [currentVersion] é a versão hoje publicada (nulo se não há).
///
/// Garante que o pacote é DESTE restaurante (o id do pacote termina no slug) — subir o pacote de
/// outro cliente trocaria o logo e o banco local dele —, que o manifesto vai junto e que os
/// manifestos são enviados por último, para o feed nunca apontar para um pacote ainda ausente.
DesktopUploadPlan planDesktopUpload({
  required String slug,
  required List<String> fileNames,
  String? currentVersion,
}) {
  final errors = <String>[];
  final warnings = <String>[];
  final names = fileNames.toSet().toList();

  final skipped = [
    for (final n in names)
      if (!(_pkgName.hasMatch(n) || _isManifest(n))) n,
  ];
  if (skipped.isNotEmpty) {
    errors.add('Arquivo(s) que não pertencem ao feed: ${skipped.join(', ')}. '
        'Escolha só os .nupkg, RELEASES, releases.win.json e assets.win.json da pasta releases.');
  }

  final packages = [
    for (final n in names)
      if (_pkgName.firstMatch(n) case final m?) (name: n, id: m.group(1)!, version: m.group(2)!, type: m.group(3)!.toLowerCase()),
  ];
  final fulls = packages.where((p) => p.type == 'full').toList();
  if (fulls.isEmpty) errors.add('Falta o pacote completo (…-full.nupkg).');

  final wrongClient = [for (final p in packages) if (!p.id.toLowerCase().endsWith('.${slug.toLowerCase()}')) p.name];
  if (wrongClient.isNotEmpty) {
    errors.add('Este pacote não é do restaurante "$slug": ${wrongClient.join(', ')}.');
  }

  if (!names.any((n) => n == 'releases.win.json' || n == 'RELEASES')) {
    errors.add('Falta o manifesto (releases.win.json ou RELEASES).');
  }

  final versions = fulls.map((p) => p.version).toSet();
  if (versions.length > 1) {
    errors.add('Há mais de uma versão completa selecionada (${versions.join(', ')}). Suba uma por vez.');
  }

  String? version;
  if (versions.length == 1) {
    version = versions.first;
    if (currentVersion != null) {
      final c = compareDesktopVersions(version, currentVersion);
      if (c == 0) {
        warnings.add('A versão $version já está publicada. O app dos clientes não vai enxergar atualização.');
      } else if (c < 0) {
        warnings.add('A versão $version é MENOR que a publicada ($currentVersion). '
            'O app não volta de versão: quem já atualizou continua na $currentVersion.');
      }
    }
  }

  int rank(String n) => _isManifest(n) ? (n == 'RELEASES' ? 3 : (n == 'releases.win.json' ? 2 : 1)) : 0;
  final order = [...names.where((n) => _pkgName.hasMatch(n) || _isManifest(n))]..sort((a, b) {
      final d = rank(a).compareTo(rank(b));
      return d != 0 ? d : a.compareTo(b);
    });

  return DesktopUploadPlan(version: version, order: order, errors: errors, warnings: warnings);
}

class DesktopReleasesApi {
  final String baseUrl;

  /// Endereço completo para baixar o instalador (o arquivo é público, como o feed de atualização).
  Uri installerUri(DesktopInstaller i) => Uri.parse('$baseUrl${i.url}');
  final String? Function() token;
  const DesktopReleasesApi(this.baseUrl, this.token);

  Map<String, String> get _headers => {
        if (token() case final t? when t.isNotEmpty) 'Authorization': 'Bearer $t',
      };

  Future<List<DesktopFeed>> listFeeds() async {
    final res = await http.get(Uri.parse('$baseUrl/api/grillflow/desktop'), headers: _headers);
    if (res.statusCode == 403) {
      throw Exception('Só o administrador da plataforma pode ver as versões do PDV.');
    }
    if (res.statusCode != 200) throw Exception('Erro ${res.statusCode} ao carregar as versões.');
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    return [
      for (final f in (data['feeds'] as List? ?? const [])) DesktopFeed.fromJson(Map<String, dynamic>.from(f as Map)),
    ];
  }

  Future<DesktopBuildsInfo> listBuilds() async {
    final res = await http.get(Uri.parse('$baseUrl/api/grillflow/desktop/builds'), headers: _headers);
    if (res.statusCode != 200) throw Exception(_error(res, 'Erro ${res.statusCode} ao carregar os builds.'));
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    return DesktopBuildsInfo(
      configured: data['configured'] == true,
      runs: [
        for (final r in (data['runs'] as List? ?? const [])) DesktopBuild.fromJson(Map<String, dynamic>.from(r as Map)),
      ],
    );
  }

  /// Dispara a Action que compila o PDV do restaurante. Lança com a mensagem do servidor se recusar.
  Future<void> startBuild(String slug, String version, {required bool publish}) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/grillflow/desktop/${Uri.encodeComponent(slug)}/build'),
      headers: {..._headers, 'Content-Type': 'application/json'},
      body: jsonEncode({'version': version, 'publish': publish}),
    );
    if (res.statusCode == 202 || res.statusCode == 200) return;
    throw Exception(_error(res, 'Erro ${res.statusCode} ao iniciar o build.'));
  }

  String _error(http.Response res, String fallback) {
    try {
      final d = jsonDecode(utf8.decode(res.bodyBytes));
      if (d is Map && d['error'] != null) return '${d['error']}';
    } catch (_) {}
    return fallback;
  }

  /// Envia um arquivo do feed. Lança com a mensagem do servidor se falhar.
  Future<void> uploadFile(String slug, String name, List<int> bytes) async {
    final uri = Uri.parse('$baseUrl/api/grillflow/desktop/${Uri.encodeComponent(slug)}/upload');
    final req = http.MultipartRequest('POST', uri)
      ..headers.addAll(_headers)
      ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: name));
    final res = await http.Response.fromStream(await req.send());
    if (res.statusCode == 200) return;
    var msg = 'Erro ${res.statusCode}';
    try {
      final d = jsonDecode(res.body);
      if (d is Map && d['error'] != null) msg = '${d['error']}';
    } catch (_) {}
    if (res.statusCode == 413) msg = 'Arquivo grande demais para o servidor (limite de 150 MB).';
    throw Exception('$name: $msg');
  }
}

final desktopReleasesApiProvider = Provider<DesktopReleasesApi>((ref) {
  final client = ref.watch(convexClientProvider);
  return DesktopReleasesApi(client.url, () => AuthNotifier.currentToken ?? ref.read(authTokenProvider));
});

/// Builds recentes do PDV na GitHub Action.
final desktopBuildsProvider = FutureProvider.autoDispose<DesktopBuildsInfo>((ref) {
  return ref.watch(desktopReleasesApiProvider).listBuilds();
});

/// Feeds por slug.
final desktopFeedsProvider = FutureProvider.autoDispose<Map<String, DesktopFeed>>((ref) async {
  final feeds = await ref.watch(desktopReleasesApiProvider).listFeeds();
  return {for (final f in feeds) f.slug: f};
});
