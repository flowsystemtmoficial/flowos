/// Implementação real para a plataforma Web.
/// Usa dart:js_interop para chamar a função JS setDynamicFavicon
/// definida no index.html.
import 'dart:js_interop';

@JS('setDynamicFavicon')
external void _jsSetFavicon(JSString url);

void setDynamicFavicon(String? logoUrl) {
  if (logoUrl == null || logoUrl.trim().isEmpty) return;
  try {
    _jsSetFavicon(logoUrl.toJS);
  } catch (e) {
    // ignore silently
  }
}
