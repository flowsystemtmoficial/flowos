# Configuração do Login com Google

Este guia descreve os passos manuais no Google Cloud Console para habilitar o login com Google no FitFlow (web + app Android/iOS).

## Projeto

- **Firebase / GCP project:** `figthflow-1c0ac`
- **Package Android:** `com.fightflowtm.app`
- **Bundle iOS:** `com.fightflowtm.app`

## 1. Tela de consentimento OAuth

1. Acesse [Google Cloud Console](https://console.cloud.google.com/) → projeto `figthflow-1c0ac`
2. **APIs & Services** → **OAuth consent screen**
3. Tipo: **External**
4. Escopos: `email`, `profile`, `openid`

## 2. Criar OAuth Client IDs

Em **APIs & Services** → **Credentials** → **Create Credentials** → **OAuth client ID**:

### Web (obrigatório)

- Tipo: **Web application**
- **Authorized JavaScript origins:**
  - `http://localhost:5173`
  - `https://fightflowtm.com.br`
  - `https://www.fightflowtm.com.br`
  - Subdomínios dos Unidades em produção (ex.: `https://minha-academia.fightflowtm.com.br`)
- Copie o **Client ID** para:
  - `VITE_GOOGLE_CLIENT_ID` (frontend)
  - `GOOGLE_CLIENT_IDS` (Convex — inclua todos os IDs)

### Android (app nativo)

- Tipo: **Android**
- Package: `com.fightflowtm.app`
- SHA-1 do keystore debug:
  ```bash
  pnpm mobile:print-sha1
  ```
  Ou manualmente:
  ```bash
  keytool -list -v -keystore "%USERPROFILE%\.android\debug.keystore" -alias androiddebugkey -storepass android -keypass android
  ```
- SHA-1 do keystore de release (quando `ANDROID_KEYSTORE_*` estiver configurado — `pnpm mobile:print-sha1`)
- Adicione o Client ID Android em `GOOGLE_CLIENT_IDS` no Convex

### iOS (opcional)

- Tipo: **iOS**
- Bundle ID: `com.fightflowtm.app`
- Adicione em `GOOGLE_CLIENT_IDS` e `VITE_GOOGLE_IOS_CLIENT_ID`

## 3. Atualizar `google-services.json`

1. Firebase Console → Project Settings → Your apps → Android app
2. Baixe o novo `google-services.json`
3. Substitua `android/app/google-services.json`
4. Execute `pnpm cap:sync`

O arquivo deve conter entradas em `oauth_client` (não vazio).

## 4. Variáveis de ambiente

Veja [`.env.example`](../.env.example):

| Variável | Onde |
|----------|------|
| `VITE_GOOGLE_CLIENT_ID` | `.env.local` (Vite) |
| `VITE_GOOGLE_IOS_CLIENT_ID` | `.env.local` (opcional) |
| `GOOGLE_CLIENT_IDS` | Convex Dashboard (web,android,ios separados por vírgula) |

## 5. Testar

1. **Web Unidade:** `/login` no subdomínio — botão "Continuar com Google"
2. **Web principal:** `fightflowtm.com.br/login`
3. **Android:** build com `pnpm build:mobile` e login com Unidade já selecionado
4. **Conta inexistente:** deve exibir erro de e-mail não cadastrado
5. **Conta existente:** deve criar sessão normal (`fightflow_token`)

## Comportamento

- Apenas usuários **já cadastrados** podem entrar (e-mail do Google deve existir no FitFlow)
- Na primeira vez, o `googleId` é vinculado à conta
- Login Google ignora exigência de senha / primeiro acesso por senha
- `mustChangePassword` é limpo ao entrar com Google
