import 'dart:js_interop';

@JS('isStandalonePwa')
external bool _jsIsStandalonePwa();

@JS('isMobileWeb')
external bool _jsIsMobileWeb();

@JS('isIosWeb')
external bool _jsIsIosWeb();

@JS('isBrowserOnline')
external bool _jsIsBrowserOnline();

@JS('isPwaInstallAvailable')
external bool _jsIsPwaInstallAvailable();

@JS('promptPwaInstall')
external JSPromise _jsPromptPwaInstall();

@JS('wasFitflowPwaInstalled')
external bool _jsWasFitflowPwaInstalled();

bool isStandalonePwa() {
  try {
    return _jsIsStandalonePwa();
  } catch (_) {
    return false;
  }
}

bool isMobileWeb() {
  try {
    return _jsIsMobileWeb();
  } catch (_) {
    return false;
  }
}

bool isIosWeb() {
  try {
    return _jsIsIosWeb();
  } catch (_) {
    return false;
  }
}

bool isBrowserOnline() {
  try {
    return _jsIsBrowserOnline();
  } catch (_) {
    return true;
  }
}

/// Mobile browser ou PWA instalado — experiência equivalente ao APK.
bool isMobileWebExperience() => isMobileWeb() || isStandalonePwa();

bool isPwaInstallAvailable() {
  try {
    return _jsIsPwaInstallAvailable();
  } catch (_) {
    return false;
  }
}

bool wasFitflowPwaInstalled() {
  try {
    return _jsWasFitflowPwaInstalled();
  } catch (_) {
    return false;
  }
}

Future<String> promptPwaInstall() async {
  try {
    final result = await _jsPromptPwaInstall().toDart;
    return result?.toString() ?? 'unavailable';
  } catch (_) {
    return 'unavailable';
  }
}
