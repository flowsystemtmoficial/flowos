import 'dart:js_interop';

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
