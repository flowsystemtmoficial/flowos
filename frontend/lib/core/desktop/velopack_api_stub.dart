/// Stub: Web / plataformas sem Velopack.
Future<bool> velopackBootstrap(List<String> args, {required String updateUrl}) async {
  return false;
}

bool get velopackSupported => false;

Future<bool> velopackIsUpdateAvailable() async => false;

Future<String?> velopackCurrentVersion() async => null;

Stream<int> velopackDownloadProgress() => const Stream<int>.empty();

Future<void> velopackUpdateAndRestart() async {}
