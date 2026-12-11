class AppConstants {
  AppConstants._();

  static const String appName = 'ConectaPlay';
  static const String appTagline = 'Seu universo de streaming';
  static const String appVersion = '1.0.0-mvp';

  /// Credenciais exclusivamente ilustrativas para facilitar o teste em modo demo.
  static const String demoUsernameHint = 'demo@conectaplay.app';
  static const String demoPasswordHint = 'demo123';

  /// Canal de suporte configurável (WhatsApp).
  /// Substitua pelo número oficial via `--dart-define=SUPPORT_WHATSAPP_URL=...`
  /// quando o ambiente de produção for habilitado.
  static const String supportWhatsappUrl = String.fromEnvironment(
    'SUPPORT_WHATSAPP_URL',
    defaultValue:
        'https://wa.me/5500000000000?text=Ol%C3%A1%2C%20preciso%20de%20suporte%20no%20ConectaPlay',
  );

  /// Chaves de armazenamento seguro (apenas sessão/tokens, nunca senhas em texto puro).
  static const String secureSessionKey = 'conectaplay_secure_session_v1';

  /// Chaves de SharedPreferences (apenas configurações não sensíveis).
  static const String prefsFavoritesKey = 'conectaplay_favorites_v1';
  static const String prefsContinueWatchingKey =
      'conectaplay_continue_watching_v1';
}
