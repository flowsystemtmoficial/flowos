import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import 'android_ota_config.dart';

class AndroidOtaRelease {
  const AndroidOtaRelease({
    required this.slug,
    required this.versionCode,
    required this.versionName,
    required this.apkUrl,
    required this.force,
  });

  final String slug;
  final int versionCode;
  final String versionName;
  final String apkUrl;
  final bool force;

  factory AndroidOtaRelease.fromJson(Map<String, dynamic> json) {
    return AndroidOtaRelease(
      slug: (json['slug'] ?? '').toString(),
      versionCode: int.tryParse('${json['versionCode']}') ?? 0,
      versionName: (json['versionName'] ?? '').toString(),
      apkUrl: (json['apkUrl'] ?? '').toString(),
      force: json['force'] == true ||
          json['force'] == 1 ||
          '${json['force']}'.toLowerCase() == 'true',
    );
  }
}

class AndroidOtaService {
  AndroidOtaService._();

  static const MethodChannel _installer =
      MethodChannel('fitflow/ota_installer');

  static bool get isSupported => !kIsWeb && Platform.isAndroid;

  static Future<AndroidOtaRelease?> fetchAvailableUpdate({String? orgSlug}) async {
    if (!isSupported) return null;

    final latestUrl = AndroidOtaConfig.resolveLatestUrl(orgSlug: orgSlug);
    if (latestUrl.isEmpty) return null;

    final info = await PackageInfo.fromPlatform();
    final localCode = int.tryParse(info.buildNumber) ?? 0;

    final res = await http
        .get(Uri.parse(latestUrl))
        .timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) return null;

    final body = jsonDecode(res.body);
    if (body is! Map<String, dynamic>) return null;

    final release = AndroidOtaRelease.fromJson(body);
    if (release.versionCode < 1 || release.apkUrl.isEmpty) return null;
    if (release.versionCode <= localCode) {
      // ignore: avoid_print
      print(
        '[AndroidOta] local=$localCode remoto=${release.versionCode} — sem update',
      );
      return null;
    }
    // ignore: avoid_print
    print(
      '[AndroidOta] update disponível local=$localCode → ${release.versionCode}',
    );
    return release;
  }

  static Future<String> downloadApk(
    AndroidOtaRelease release, {
    void Function(int percent)? onProgress,
  }) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/fitflow_ota_${release.versionCode}.apk');
    if (await file.exists()) {
      try {
        await file.delete();
      } catch (_) {}
    }

    final client = http.Client();
    try {
      final req = http.Request('GET', Uri.parse(release.apkUrl));
      final streamed =
          await client.send(req).timeout(const Duration(minutes: 15));
      if (streamed.statusCode != 200) {
        throw Exception('Download falhou (HTTP ${streamed.statusCode})');
      }

      final total = streamed.contentLength ?? 0;
      final sink = file.openWrite();
      var received = 0;
      await for (final chunk in streamed.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0 && onProgress != null) {
          onProgress(((received / total) * 100).round().clamp(0, 100));
        }
      }
      await sink.flush();
      await sink.close();
      onProgress?.call(100);
      return file.path;
    } finally {
      client.close();
    }
  }

  static Future<void> installApk(String path) async {
    if (await Permission.requestInstallPackages.isDenied) {
      final status = await Permission.requestInstallPackages.request();
      if (!status.isGranted) {
        throw Exception(
          'Permissão para instalar apps necessária. Ative em Configurações.',
        );
      }
    }

    final file = File(path);
    if (!await file.exists()) {
      throw Exception('APK baixado não encontrado.');
    }

    try {
      await _installer.invokeMethod<void>('installApk', {'path': path});
    } on PlatformException catch (e) {
      throw Exception(e.message ?? 'Falha ao abrir o instalador.');
    }
  }
}
