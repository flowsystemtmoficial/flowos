# FitFlow

Plataforma multi-tenant para academias (Unidades): gestão de alunos, financeiro, eventos, loja, portal público e app mobile (Capacitor).

## Requisitos

- Node.js 20+
- pnpm 10+
- Conta [Convex](https://convex.dev) e [Vercel](https://vercel.com) (deploy web)

## Setup local

```bash
pnpm install
cp .env.example .env.local
# Preencha VITE_CONVEX_URL e variáveis Convex (Dashboard → Settings → Environment Variables)
```

### Backend (Convex)

```bash
pnpm convex:dev
```

Use `convex dev` para desenvolvimento com watch. Para enviar alterações sem login interativo, defina `CONVEX_DEPLOY_KEY` em `.env.local` (deploy key do dashboard) e rode `npx convex deploy` — com chave de **dev**, o alvo é o deployment de desenvolvimento; com chave de **prod**, o de produção.

Variáveis obrigatórias no Convex Dashboard:

- `SUPER_ADMIN_PASSWORD` — senha do painel super-admin (sem fallback no código)
- `RESEND_API_KEY` — envio de e-mails (opcional em dev)
- `GOOGLE_CLIENT_IDS` — login Google (se habilitado)

### Frontend

```bash
pnpm dev
```

App em `http://localhost:5173` (porta pode variar).

## Scripts úteis

| Comando | Descrição |
|---------|-----------|
| `pnpm validate` | Biome + typecheck + testes + build |
| `pnpm check` | Lint/format Biome |
| `pnpm typecheck` | TypeScript |
| `pnpm test` | Vitest (libs Convex) |
| `pnpm build` | Build produção Vite |
| `pnpm convex:deploy` | Deploy Convex **produção** |

## Deploy

- **Web**: Vercel — configure `VITE_CONVEX_URL` no projeto
- **Convex (dev)**: `CONVEX_DEPLOY_KEY` em `.env.local` + `npx convex deploy`, ou CI via [`.github/workflows/convex-deploy.yml`](.github/workflows/convex-deploy.yml)
- **Convex (dev) — secret no GitHub**: após `gh auth login`, rode `powershell -File scripts/set-github-convex-deploy-secret.ps1` (lê a chave de `.env.local` e cria o secret `CONVEX_DEPLOY_KEY`)
- **Convex (prod)**: `pnpm convex:deploy` com production deploy key após testes
- **Mobile**: `pnpm build:mobile` + Android Studio / Xcode

## Publicação mobile (Play Store)

Guia completo: [`docs/mobile-store-release.md`](docs/mobile-store-release.md)

### Passos essenciais

1. **Keystore** — crie uma vez e guarde backup seguro:
   ```bash
   keytool -genkeypair -v -keystore fitflow-release.keystore -alias fitflow -keyalg RSA -keysize 2048 -validity 10000
   ```
2. **Variáveis** — configure `ANDROID_KEYSTORE_*` e `VITE_CONVEX_URL` de produção (veja [`.env.example`](.env.example))
3. **OAuth / Firebase** — `pnpm mobile:print-sha1` → cadastre SHA-1 no Google Cloud → baixe `google-services.json` para `android/app/` (template: [`android/app/google-services.json.example`](android/app/google-services.json.example))
4. **Build** — `pnpm check:mobile-release` → `pnpm build:mobile:release` → AAB em `android/app/build/outputs/bundle/release/`
5. **Play Console** — teste interno → teste fechado (12 testadores, 14 dias) → produção

### Comandos mobile

| Comando | Descrição |
|---------|-----------|
| `pnpm build:mobile` | Build web nativo + `cap sync` |
| `pnpm build:mobile:debug-apk` | APK debug para teste em dispositivo |
| `pnpm build:mobile:release` | AAB assinado para Play Store |
| `pnpm check:mobile-release` | Valida keystore, Convex URL e google-services |
| `pnpm mobile:print-sha1` | SHA-1 debug/release para OAuth Android |
| `pnpm mobile:assets` | Gera ícones e splash nativos |

### CI (GitHub Actions)

Workflow manual [`.github/workflows/mobile-release.yml`](.github/workflows/mobile-release.yml) — configure os secrets:

- `ANDROID_KEYSTORE_BASE64` — keystore em base64 (`base64 -w0 fitflow-release.keystore`)
- `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`
- `GOOGLE_SERVICES_JSON` — conteúdo do `google-services.json`
- `VITE_CONVEX_URL`, `VITE_GOOGLE_CLIENT_ID`, `VITE_GOOGLE_LOGIN_ENABLED`

## Estrutura

```
convex/          Backend Convex (queries, mutations, crons)
src/             Frontend React + Vite
android/ ios/    Capacitor (app nativo)
scripts/         Build, backup, utilitários
```

## API de membros

Preferir `api.members.*` para operações de alunos/instrutores. Exports legados em `convex/students.ts` são reexportados por `convex/members.ts` e serão removidos gradualmente.
