# Assets mobile (Capacitor)

Arte gerada automaticamente a partir de `resources/icon-source.png` (marca branca sem fundo, normalmente copiada de `Logo.png` na raiz do repositório). O script compõe o fundo laranja `#FF5500` nos ícones e splashes.

## Arquivo fonte

- `icon-source.png` — marca FightFlow sem fundo (PNG transparente)
- `icon.png` — ícone 1024×1024 (gerado pelo script, marca + fundo laranja)
- `splash.png` — splash 2732×2732 (gerado pelo script)

## Gerar tudo (ícones nativos + lojas + PWA + web)

```bash
pnpm mobile:assets
```

O script [`scripts/generate-mobile-assets.mjs`](../scripts/generate-mobile-assets.mjs) atualiza:

- `resources/icon.png` e `resources/splash.png`
- `resources/generated/` — PNGs para Play Store / App Store (regenerados por `pnpm mobile:assets`)
  - `icon-play-store-512.png` — ícone da loja
  - `feature-graphic-play-store-1024x500.png` — banner 1024×500 (gráfico de funcionalidades)
- `public/splash-mark.png` — marca transparente para splash web
- `public/pwa-192.png`, `pwa-512.png`, `maskable-512.png`, `apple-touch-icon.png` — PWA
- `public/logo.svg` e `public/favicon.svg` — web (landing, login, aba do browser)
- `android/app/src/main/res/mipmap-*/` — ícones do launcher
- `android/app/src/main/res/drawable*/splash.png` — splash Android
- `ios/App/App/Assets.xcassets/AppIcon.appiconset/` — ícone iOS
- `ios/App/App/Assets.xcassets/Splash.imageset/` — splash iOS

Depois, gere o APK/AAB:

```bash
pnpm build:mobile
pnpm cap:android
```

**Importante:** desinstale o app antigo antes de instalar o novo build para ver o ícone atualizado no launcher.
