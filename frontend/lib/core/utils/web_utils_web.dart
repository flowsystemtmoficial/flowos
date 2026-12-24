import 'dart:js_interop';

import 'package:web/web.dart' as web;

@JS('setDynamicFavicon')
external void _jsSetFavicon(JSString url);

@JS('setWebAppMeta')
external void _jsSetWebAppMeta(JSString title, JSString? themeColorHex);

void setDynamicFavicon(String? logoUrl) {
  if (logoUrl == null || logoUrl.trim().isEmpty) return;
  try {
    _jsSetFavicon(logoUrl.toJS);
  } catch (_) {}
}

void setWebAppMeta({required String title, String? themeColorHex}) {
  try {
    _jsSetWebAppMeta(
      title.toJS,
      themeColorHex == null || themeColorHex.isEmpty ? null : themeColorHex.toJS,
    );
  } catch (_) {}
}

web.AudioContext? _audioCtx;

/// Toca um "ding" de duas notas via Web Audio (sem asset). Sucesso = tom
/// ascendente; falha = tom descendente. Retorna false se o navegador bloquear.
bool playWebNotificationSound({bool success = true}) {
  try {
    final ctx = _audioCtx ??= web.AudioContext();
    if (ctx.state == 'suspended') ctx.resume();
    final notes = success ? const [880.0, 1318.5] : const [440.0, 311.1];
    final now = ctx.currentTime;
    for (var i = 0; i < notes.length; i++) {
      final osc = ctx.createOscillator();
      final gain = ctx.createGain();
      osc.type = 'sine';
      osc.frequency.value = notes[i];
      final t0 = now + i * 0.18;
      gain.gain.setValueAtTime(0.0001, t0);
      gain.gain.exponentialRampToValueAtTime(0.35, t0 + 0.02);
      gain.gain.exponentialRampToValueAtTime(0.0001, t0 + 0.6);
      osc.connect(gain);
      gain.connect(ctx.destination);
      osc.start(t0);
      osc.stop(t0 + 0.65);
    }
    return true;
  } catch (_) {
    return false;
  }
}

void requestWebNotificationPermission() {
  try {
    if (web.Notification.permission == 'default') {
      web.Notification.requestPermission();
    }
  } catch (_) {}
}

void showWebNotification(String title, String body) {
  try {
    if (web.Notification.permission != 'granted') return;
    web.Notification(title, web.NotificationOptions(body: body));
  } catch (_) {}
}

// ── Web Push e número no ícone do PWA (web/push.js) ──

@JS('fgaPush.status')
external JSPromise<JSString> _jsPushStatus();

@JS('fgaPush.pedirPermissao')
external JSPromise<JSBoolean> _jsPushPermission();

@JS('fgaPush.inscrever')
external JSPromise<JSString> _jsPushSubscribe(JSString publicKey);

@JS('fgaPush.atual')
external JSPromise<JSString> _jsPushCurrent();

@JS('fgaPush.remover')
external JSPromise<JSString> _jsPushUnsubscribe();

@JS('fgaPush.ativo')
external bool get _jsPushActive;

@JS('fgaPush.badge')
external void _jsBadge(int total);

@JS('fgaPush.ouvir')
external void _jsPushListen(JSFunction? callback);

Future<String> webPushStatus() async {
  try {
    return (await _jsPushStatus().toDart).toDart;
  } catch (_) {
    return 'unsupported';
  }
}

Future<bool> askWebPushPermission() async {
  try {
    return (await _jsPushPermission().toDart).toDart;
  } catch (_) {
    return false;
  }
}

/// Devolve a inscrição em JSON, ou '' se o navegador recusar.
Future<String> subscribeWebPush(String publicKey) async {
  try {
    return (await _jsPushSubscribe(publicKey.toJS).toDart).toDart;
  } catch (_) {
    return '';
  }
}

Future<String> currentWebPushSubscription() async {
  try {
    return (await _jsPushCurrent().toDart).toDart;
  } catch (_) {
    return '';
  }
}

/// Devolve o endpoint removido ('' se não havia).
Future<String> unsubscribeWebPush() async {
  try {
    return (await _jsPushUnsubscribe().toDart).toDart;
  } catch (_) {
    return '';
  }
}

bool get isWebPushActive {
  try {
    return _jsPushActive;
  } catch (_) {
    return false;
  }
}

void setAppBadge(int total) {
  try {
    _jsBadge(total);
  } catch (_) {}
}

void listenWebPush(void Function(String avisoJson)? onPush) {
  try {
    _jsPushListen(onPush == null ? null : ((JSString json) => onPush(json.toDart)).toJS);
  } catch (_) {}
}
