# ConectaPlay

Aplicativo de streaming em Flutter + Dart (MVP funcional em modo de demonstração), com tema escuro próprio (azul-marinho profundo, azul elétrico e roxo), arquitetura modular por responsabilidades e preparado para rodar junto aos demais aplicativos no `dashboard-csharp`.

## Estrutura do Projeto

```text
lib/
  main.dart
  app/
    app.dart          # MaterialApp.router e tema global
    routes.dart         # Configuração GoRouter e guardas de sessão
    theme.dart          # Paleta escura e componentes ConectaPlay
  core/
    constants/          # APP_ENV, constantes de app e suporte configurável
    errors/             # AppException
    network/            # ApiClient (Dio) preparado para backend próprio
    storage/            # SecureStorageService e PreferencesService
    widgets/            # Logo, cards, headers e estados (loading/empty/error)
  data/
    models/             # MediaItem, SeriesItem, ChannelItem, UserSession, PlaybackRequest
    repositories/       # Contratos + implementações Demo (catálogo, auth, favoritos, mídia)
    services/           # Contratos pendentes de backend próprio e fonte autorizada
  features/
    auth/               # SplashScreen, LoginScreen e AuthNotifier
    home/               # MainShellScreen (NavigationBar/Rail) e HomeScreen
    movies/             # MoviesScreen e MovieDetailScreen
    series/             # SeriesScreen e SeriesDetailScreen
    channels/           # ChannelsScreen (canais ilustrativos de demonstração)
    player/             # PlayerScreen integrado (video_player)
    favorites/          # FavoritesScreen e FavoritesNotifier (persistência local)
    profile/            # AccountScreen (dados de assinatura demo e WhatsApp)
```

## Como Executar

### 1. Pelo `dashboard-csharp`
O módulo **ConectaPlay** está registrado no `dashboard-csharp` (`CatalogService` e `ModuleConfig`), permitindo iniciar em `web`, `webserver`, `wifi` ou `mobile`, além de gerar APK local.

### 2. Via CLI Flutter
Dentro da pasta `conectaplay/`:

```bash
flutter pub get
flutter run --dart-define=APP_ENV=demo
```

Para rodar análise estática e testes:

```bash
flutter analyze
flutter test
```

Para gerar APK de demonstração:

```bash
flutter build apk --release --dart-define=APP_ENV=demo
```

## Modo de Demonstração (`APP_ENV=demo`)

- Por padrão, `APP_ENV` assume o valor `demo`.
- **Credenciais de demonstração:** `demo@conectaplay.app` / `demo123` (ou botão **Entrar no Modo Demonstração**).
- Os filmes, séries, canais e assinatura exibidos são **fictícios**, utilizando apenas vídeos públicos de teste autorizados (`commondatastorage.googleapis.com/gtv-videos-bucket/sample/...`).
- O link de suporte via WhatsApp pode ser customizado em build com `--dart-define=SUPPORT_WHATSAPP_URL=https://wa.me/...`.

## Integração Futura (Pendente)

Os contratos em `lib/data/services/backend_integration_contracts.dart` documentam o que está pendente de documentação e autorização:
- **`BackendAuthContract`**: autenticação, validação e encerramento de sessão no backend próprio do ConectaPlay.
- **`SubscriptionContract`**: consulta de assinatura, vencimento e conexões via backend próprio (a integração com a API Sigma ocorre **exclusivamente no servidor**, nunca no APK).
- **`AuthorizedMediaSourceContract`**: resolução de catálogo e URLs de reprodução a partir de fonte devidamente autorizada (a API Sigma não fornece catálogo ou URLs de mídia).
