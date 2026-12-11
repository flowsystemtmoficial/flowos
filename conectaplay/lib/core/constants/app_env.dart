/// Configuração central de ambiente do aplicativo ConectaPlay.
///
/// Por padrão executa em modo demonstração (`APP_ENV=demo`).
/// Para builds futuros após documentação e autorização do backend/fornecedor:
/// `flutter build apk --dart-define=APP_ENV=production --dart-define=API_BASE_URL=...`
enum AppEnvironment {
  demo,
  production;

  bool get isDemo => this == AppEnvironment.demo;
}

class AppEnv {
  AppEnv._();

  static const String rawEnv = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'demo',
  );

  /// URL base do backend próprio do ConectaPlay (injetada via `--dart-define`).
  /// Mantida vazia em modo demonstração.
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  static AppEnvironment get current =>
      rawEnv.toLowerCase() == 'production'
          ? AppEnvironment.production
          : AppEnvironment.demo;

  static bool get isDemo => current.isDemo;
}
