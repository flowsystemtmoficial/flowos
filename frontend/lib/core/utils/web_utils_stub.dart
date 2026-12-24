/// Stub para plataformas não-web (mobile/desktop).
void setDynamicFavicon(String? logoUrl) {}

void setWebAppMeta({required String title, String? themeColorHex}) {}

/// Toca um "ding" de notificação. No-op fora da web (o chamador usa SystemSound).
bool playWebNotificationSound({bool success = true}) => false;

/// Pede permissão de notificação do navegador (no-op fora da web).
void requestWebNotificationPermission() {}

/// Mostra notificação nativa do navegador (no-op fora da web).
void showWebNotification(String title, String body) {}

// Web Push e número no ícone do PWA: só na web.
Future<String> webPushStatus() async => 'unsupported';
Future<bool> askWebPushPermission() async => false;
Future<String> subscribeWebPush(String publicKey) async => '';
Future<String> currentWebPushSubscription() async => '';
Future<String> unsubscribeWebPush() async => '';
bool get isWebPushActive => false;
void setAppBadge(int total) {}
void listenWebPush(void Function(String avisoJson)? onPush) {}
