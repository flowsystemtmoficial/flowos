/// Utilitário de integração web — usa importação condicional para
/// selecionar automaticamente a implementação correta:
///   - web_utils_web.dart  → plataforma Web (usa dart:js_interop)
///   - web_utils_stub.dart → mobile/desktop (no-op silencioso)
export 'web_utils_stub.dart'
    if (dart.library.js_interop) 'web_utils_web.dart';
