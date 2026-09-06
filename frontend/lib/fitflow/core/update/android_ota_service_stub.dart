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

  static bool get isSupported => false;

  static Future<AndroidOtaRelease?> fetchAvailableUpdate({String? orgSlug}) async =>
      null;

  static Future<String> downloadApk(
    AndroidOtaRelease release, {
    void Function(int percent)? onProgress,
  }) async {
    throw UnsupportedError('OTA Android indisponível nesta plataforma');
  }

  static Future<void> installApk(String path) async {
    throw UnsupportedError('OTA Android indisponível nesta plataforma');
  }
}
