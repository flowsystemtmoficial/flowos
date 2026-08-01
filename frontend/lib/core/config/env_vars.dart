import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Utilitário centralizado para leitura segura das chaves de ambiente.
/// As chaves são injetadas em memória na inicialização do `main_*.dart`.
class EnvVars {
  static String get convexUrl {
    return dotenv.env['CONVEX_URL'] ?? 'URL_CONVEX_NAO_ENCONTRADA';
  }

  static String get clerkPublishableKey {
    return dotenv.env['CLERK_PUBLISHABLE_KEY'] ?? 'CHAVE_CLERK_NAO_ENCONTRADA';
  }
}
