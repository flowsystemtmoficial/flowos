import 'dart:io';

import 'package:flutter/foundation.dart';

/// Desktop IO entry. Velopack updater is desktop-only and the package is not
/// in pubspec for mobile APK builds — keep no-ops here so Android/iOS compile.
/// Re-enable with `velopack_flutter` when shipping GrillFlow Windows updates.
bool get velopackSupported =>
    !kIsWeb && (Platform.isWindows || Platform.isMacOS || Platform.isLinux);

Future<bool> velopackBootstrap(
  List<String> args, {
  required String updateUrl,
}) async {
  return false;
}

Future<bool> velopackIsUpdateAvailable() async => false;

Future<String?> velopackCurrentVersion() async => null;

Stream<int> velopackDownloadProgress() => const Stream<int>.empty();

Future<void> velopackUpdateAndRestart() async {}
