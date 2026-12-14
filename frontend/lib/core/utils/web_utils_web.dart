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
