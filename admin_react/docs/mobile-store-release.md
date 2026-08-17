# Publicação FitFlow — Play Store e App Store

Este guia complementa o wrapper Capacitor (`android/`, `ios/`). Execute builds mobile com:

```bash
# Defina VITE_CONVEX_URL de produção no ambiente antes do build
pnpm build:mobile
```

## Pré-requisitos

| Item | Android | iOS |
|------|---------|-----|
| Conta desenvolvedor | Google Play Console (~US$ 25 único) | Apple Developer (~US$ 99/ano) |
| IDE | Android Studio | Mac + Xcode |
| Identificador | `com.fightflowtm.app` | mesmo bundle ID |

## Versionamento e assinatura release

O `versionCode` e `versionName` são lidos de [`mobile-version.json`](../../mobile-version.json) no build Android. Incremente `versionCode` a cada upload na Play Store.

### Ferramentas auxiliares

```bash
pnpm mobile:print-sha1        # SHA-1 debug/release para OAuth Android
pnpm check:mobile-release     # Valida keystore, Convex URL e google-services.json
```

### Assinatura via variáveis de ambiente

Configure antes de `pnpm build:mobile:release`:

- `ANDROID_KEYSTORE_PATH` — caminho absoluto do keystore
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

O `android/app/build.gradle` aplica `signingConfig` release automaticamente quando `ANDROID_KEYSTORE_PATH` está definido.

### Modelos de reconhecimento facial

O build mobile copia modelos face-api para `public/models/face-api` via `pnpm mobile:face-models` (incluído em `build:mobile`).

## Distribuir APK de teste (sideload)

Para instalar em celulares fora da Play Store (testadores, demos):

```bash
pnpm build:mobile:debug-apk
```

Isso gera e valida o APK assinado com chave debug e copia para:

`dist/mobile/FitFlow-{versionName}-debug.apk`

### Checklist antes de enviar

1. Rode `pnpm verify:mobile-apk` — confirme tamanho (~30–40 MB) e assinatura OK
2. Envie o arquivo **`.apk` completo**, sem compactar em ZIP
3. **WhatsApp (mais confiável):** anexe como **Documento**, não como link do Drive
4. **Google Drive:** compartilhe com link público → no celular use **⋮ → Download** (não abrir preview)
5. No celular, confira se o tamanho baixado bate com o do PC
6. Instale pela pasta **Downloads** ou **Arquivos**
7. Habilite instalação de fontes desconhecidas para o app usado (Chrome, Arquivos, WhatsApp)
8. Se já existir FitFlow instalado, desinstale antes de testar outro build debug

### Erro "Ocorreu um problema ao analisar o pacote"

Quase sempre significa arquivo **corrompido no download** ou **bloqueio do instalador MIUI/HyperOS (Xiaomi/Redmi/POCO)** — não incompatibilidade do app.

| Causa | Solução |
|-------|---------|
| Download truncado pelo Drive | Reenviar como documento no WhatsApp |
| Preview do Drive em vez de download | Usar ⋮ → Download no celular |
| **Celular Xiaomi / Redmi / POCO** | Ver seção MIUI abaixo |
| Arquivo `.aab` renomeado para `.apk` | Usar `build:mobile:debug-apk`, não `build:mobile:release` |
| APK release sem keystore | Para teste use debug; para release configure `ANDROID_KEYSTORE_*` |

### Celulares Xiaomi / Redmi / POCO (MIUI / HyperOS)

Se o tamanho do APK no celular bate com o do PC (~33–35 MB) e o erro continua, o APK provavelmente está íntegro e o **instalador da MIUI está bloqueando**.

Tente nesta ordem:

1. **Desinstale** qualquer versão anterior do FitFlow
2. Baixe o APK e instale pelo app **Downloads** (Gerenciador de downloads da MIUI), tocando na notificação de download concluído — não abra pelo WhatsApp
3. **Opções do desenvolvedor** → role até o fim → desative **Otimização MIUI** ou **Otimização do sistema** (HyperOS). Se não aparecer: toque em **Redefinir para valores padrão** algumas vezes até surgir
4. Reinstale o APK e, se quiser, reative a otimização depois
5. Em **Configurações → Privacidade → Instalar apps desconhecidos**, permita para **Arquivos**, **Chrome** e **WhatsApp**

Alternativa com cabo USB:

```bash
adb install -r dist/mobile/FitFlow-1.1.0-debug.apk
```

### Instalar via USB (diagnóstico)

```bash
adb install -r dist/mobile/FitFlow-1.1.0-debug.apk
```

Mensagens úteis: `INSTALL_PARSE_FAILED_NOT_APK` (arquivo inválido), `INSTALL_FAILED_VERSION_DOWNGRADE` (desinstale a versão anterior).

1. Usuário abre o app → **Login** (e-mail e senha ou biometria).
2. Academia vinculada à conta é selecionada automaticamente e salva em `@capacitor/preferences`.
3. Plataforma completa (gestor, instrutor, aluno, portal).
4. **Trocar academia**: menu lateral ou Segurança → faz logout para entrar com outra conta.
5. Deep link: `fitflow://unidade/{subdomain}` (ex.: `fitflow://unidade/meuct`) — pré-preenche academia para autoatendimento/matrícula.

## Android (Play Store)

### 1. Build assinado (AAB)

1. Abra o projeto: `pnpm cap:android`
2. Android Studio → **Build → Generate Signed Bundle / APK**
3. Crie ou use keystore de release (guarde backup seguro).
4. Gere **Android App Bundle (.aab)**.

### 2. Conta pessoal nova (Google)

- Teste fechado: **12 testadores** opt-in por **14 dias** consecutivos antes de produção.
- Conta **organização** (CNPJ + D-U-N-S) pode dispensar esse passo.

### 3. Play Console

1. Criar app → FitFlow.
2. Upload AAB em **Produção** ou **Teste interno/fechado**.
3. **Data safety**: câmera, dados pessoais, identificadores.
4. Classificação de conteúdo, screenshots (phone + tablet), descrição PT-BR.
5. Política de privacidade: URL pública (ex. `https://fightflowtm.com.br/privacidade`).
6. Pagamentos: mensalidades/Pix são serviços de academia (fora de IAP digital).

### 4. Permissões já configuradas

- `INTERNET`, `POST_NOTIFICATIONS`, `CAMERA` em `android/app/src/main/AndroidManifest.xml`

## Ícone e nome do Unidade na gaveta (White-label Android)

Unidades com `brandedLauncher` ativo (toggle no CRM admin) trocam ícone e nome na gaveta do celular após login no app Android.

### Build com logos dos Unidades premium

Antes de gerar AAB/APK para release, rode (requer `VITE_CONVEX_URL` apontando para produção):

```bash
pnpm mobile:branded-launchers
```

O script [`scripts/generate-branded-launcher-assets.mjs`](../scripts/generate-branded-launcher-assets.mjs):

1. Busca Unidades com `brandedLauncher: true` no Convex
2. Baixa logos e gera mipmaps full-bleed + adaptive icons (API 26+) + `activity-alias` no AndroidManifest
3. Atualiza [`src/lib/branded-launcher-manifest.ts`](../src/lib/branded-launcher-manifest.ts)

**Formato recomendado da logo:** PNG quadrada, mínimo 512×512 px, emblema centralizado (~90% do canvas). O ícone usa a logo em **tamanho proporcional** (sem crop) sobre fundo escuro neutro (`#1a1a1a` ou `primaryColor` do Unidade), que some na gaveta escura — só a logo fica visível.

Esse passo já roda automaticamente em `pnpm build:mobile`.

### Checklist release com Unidade novo no plano

1. Ativar toggle **App na gaveta** no CRM para o Unidade
2. Confirmar que o Unidade tem logo PNG cadastrada
3. Incrementar `versionCode` em [`mobile-version.json`](../mobile-version.json)
4. `pnpm build:mobile:release` (ou debug APK para teste)
5. Publicar na Play Store

### Limitações

- Unidade ativado **depois** do último release só entra no ícone na **próxima versão** publicada
- Logo alterada no painel exige rebuild + nova versão
- Alguns launchers (Samsung, Xiaomi/HyperOS) podem demorar a atualizar o ícone na gaveta
- A listagem na Play Store continua com marca FitFlow; personalização é na gaveta após login
- iOS: fora do escopo v1

- Deep link `fitflow://unidade`

### 5. Push notifications (FCM)

1. [Firebase Console](https://console.firebase.google.com) → criar projeto.
2. Adicionar app Android com package `com.fightflowtm.app`.
3. Baixar `google-services.json` → `android/app/google-services.json` (não commitar; use [`google-services.json.example`](../android/app/google-services.json.example) como referência).
4. **Project Settings → Service accounts** → gerar chave JSON.
5. No **Convex Dashboard → Environment Variables**, adicione **uma** das opções abaixo:

   **Opção A (recomendada):** `FCM_SERVICE_ACCOUNT_JSON` — cole o conteúdo **inteiro** do arquivo `.json` baixado (deve começar com `{` e conter `type`, `project_id`, `private_key`, `client_email`, etc.). Não cole só o `private_key` nem o `private_key_id`.

   **Opção B:** três variáveis separadas (útil se o JSON com quebras de linha falhar no painel):
   - `FCM_PROJECT_ID` — ex.: `meu-projeto-firebase`
   - `FCM_CLIENT_EMAIL` — ex.: `firebase-adminsdk-xxxxx@meu-projeto.iam.gserviceaccount.com`
   - `FCM_PRIVATE_KEY` — a chave privada completa, incluindo `-----BEGIN PRIVATE KEY-----` e `-----END PRIVATE KEY-----` (pode usar `\n` no lugar das quebras de linha)
6. Rebuild: `pnpm build:mobile` e gerar novo APK/AAB.

**Teste:** logar como admin no app → Preferências de notificação → Ativar push → concluir matrícula pública em outro dispositivo.

## iOS (App Store)

### 1. Certificados

1. [Apple Developer](https://developer.apple.com) → Certificates, Identifiers & Profiles.
2. App ID: `com.fightflowtm.app` com Push (futuro) e Associated Domains se necessário.
3. Provisioning Profile **App Store** ou Development para TestFlight.

### 2. Archive

1. `pnpm cap:ios` (requer Mac).
2. Xcode → selecione **Any iOS Device** → **Product → Archive**.
3. **Distribute App** → App Store Connect → Upload.

### 3. App Store Connect

1. TestFlight → beta interna.
2. Metadados, screenshots (6.7" e 6.1"), categoria Negócios/Educação.
3. **App Privacy**: câmera, dados de rosto, e-mail.
4. `Info.plist` já inclui `NSCameraUsageDescription` e URL scheme `fitflow`.

## Assets de marketing e ícone do app

```bash
pnpm mobile:assets
```

Isso gera a logo FitFlow (lutador laranja) em todos os tamanhos nativos Android/iOS, além de:

- `resources/generated/icon-512.png` (Play Store)
- `resources/generated/icon-1024.png` (App Store)
- `public/apple-touch-icon.png` (PWA)

Após alterar a marca, rode `pnpm mobile:assets` e depois `pnpm build:mobile` antes de gerar o APK/AAB.

Screenshots: capture login, dashboard, portal, Pix, presença facial no emulador/dispositivo.

## Conformidade com políticas do Google Play

Pontos essenciais antes da revisão:

- **Exclusão de conta**: URL pública `https://www.fightflowtm.com.br/privacidade#exclusao` (também acessível em Configurações → Segurança no app)
- **Data safety**: declarar dados pessoais, financeiros, fotos/biometria facial e identificadores de dispositivo
- **White-label**: explicar na descrição da loja que o ícone na gaveta pode mudar após login (plano white-label)
- **Pagamentos**: Pix/mensalidades são serviços da academia — fora do Google Play Billing
- **UGC**: denúncias via `suporte@fightflowtm.com.br` (assunto "Denúncia de conteúdo") — ver Termos de Uso §7

## Checklist pós-implementação

- [ ] `VITE_CONVEX_URL` de produção no CI do `build:mobile`
- [ ] `FCM_SERVICE_ACCOUNT_JSON` configurada no Convex (push de novos alunos)
- [ ] `android/app/google-services.json` presente no build local (não versionar)
- [ ] Testar push nativo: admin no app + matrícula pública em outro dispositivo
- [ ] Testar câmera / presença facial em dispositivo real
- [ ] Testar deep link `fitflow://unidade/seu-subdominio`
- [ ] Testar troca de academia + logout
- [ ] Revisar telas admin densas no celular (scroll horizontal)

## Comandos úteis

| Comando | Descrição |
|---------|-----------|
| `pnpm build:mobile` | Build web + `cap sync` |
| `pnpm build:mobile:debug-apk` | Build + APK debug assinado em `dist/mobile/` |
| `pnpm verify:mobile-apk` | Valida tamanho e assinatura do APK debug |
| `pnpm build:mobile:release` | Build + AAB release (Play Store) |
| `pnpm check:mobile-release` | Valida pré-requisitos de release |
| `pnpm mobile:print-sha1` | Imprime SHA-1 para OAuth Android |
| `pnpm cap:android` | Abrir Android Studio |
| `pnpm cap:ios` | Abrir Xcode (Mac) |
| `pnpm mobile:assets` | Gerar ícones nativos Android/iOS + PNGs de loja |
