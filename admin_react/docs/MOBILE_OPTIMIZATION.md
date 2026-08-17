# Otimização mobile (Capacitor) — FitFlow

Guia de baseline, builds e checklist de regressão após as otimizações mobile.

## Builds

| Comando | Uso |
|---------|-----|
| `pnpm build` | SPA web + PWA (produção Vercel) |
| `pnpm build:analyze` | Build web + relatório `dist/stats.html` (bundle visualizer) |
| `pnpm build:native` | Artefato enxuto para Capacitor (`VITE_NATIVE_BUILD=true`, sem PWA) |
| `pnpm build:mobile` | `build:native` + `npx cap sync` |
| `pnpm build:mobile:release` | Build nativo + sync + `gradlew bundleRelease` (AAB) |

### Diferenças do build nativo

- PWA/Workbox desabilitados (`vite.config.ts`)
- Vercel Analytics e Speed Insights omitidos (`WebAnalytics.tsx`)
- Rotas de marketing/admin públicas substituídas por stubs lazy (`nativeBuildLazy.ts`)
- Chunks manuais: `vendor`, `konva`, `jspdf`, `xlsx`, `framer-motion`, `recharts`, `face-api`
- `build.target: es2020` para WebView Android

### Baseline pós-otimização de carregamento (jun/2026)

Medições após lazy loading, vendor chunk e queries condicionais:

| Artefato | Tamanho `dist/` |
|----------|-----------------|
| Web (`pnpm build`) | ~31 MB (inclui PWA precache e workbox) |
| Native (`pnpm build:native`) | ~31 MB |

Chunks nomeados relevantes: `vendor` (~418 kB), `SidebarDesktop` (lazy, desktop + drawer mobile), `recharts`, `face-api`, rotas lazy por módulo.

Para análise detalhada: `pnpm build:analyze` → abrir `dist/stats.html`.

## Métricas — baseline e como medir

Registrar **antes** e **depois** de mudanças relevantes.

### Tamanho do artefato web

```bash
pnpm build:native
# Windows PowerShell:
(Get-ChildItem -Recurse dist | Measure-Object -Property Length -Sum).Sum / 1MB
# Linux/macOS:
du -sh dist
```

### Tamanho APK/AAB

Após `pnpm build:mobile:release`:

```bash
# AAB gerado em:
# android/app/build/outputs/bundle/release/app-release.aab

# APK universal (debug de tamanho):
cd android && ./gradlew assembleRelease
# android/app/build/outputs/apk/release/app-release.apk
```

### JS parseado no cold start

1. Conectar dispositivo Android com USB debugging
2. Chrome → `chrome://inspect` → WebView do app
3. Performance: gravar desde splash até bottom nav interativa
4. Anotar: **TTI** (tempo até primeira interação), **JS heap** após login

### Queries Convex no Dashboard

No [Convex Dashboard](https://dashboard.convex.dev) → Logs, abrir `/` autenticado como admin:

- Contar subscriptions ativas em `getDashboardStats`, `getSidebarFinanceSummary`, `listByCTPaginated`
- Meta pós-otimização: uma subscription de overview por shell; paginação real em listagens

### Time to interactive (TTI)

| Marco | Como observar |
|-------|----------------|
| Splash nativo | `capacitor.config.ts` → `launchShowDuration` (800ms) |
| Splash escondido | `MobileCtProvider` chama `SplashScreen.hide()` |
| Bottom nav clicável | Primeiro tap em aba responde sem delay perceptível |

## Checklist de regressão mobile

Executar em dispositivo físico ou emulador após cada release candidate.

### Autenticação e Unidade

- [ ] Login nativo (email/senha ou fluxo existente)
- [ ] Unidade persistido entre sessões (`MobileCtProvider`)
- [ ] Troca de Unidade (`SwitchCtButtonCompact`)

### Navegação

- [ ] Bottom nav: Início, Membros, Academia, Financeiro, Mais
- [ ] Lazy por aba: abrir Financeiro → só chunk da aba ativa (ver Network no remote debug)
- [ ] Botão voltar Android não fecha app indevidamente
- [ ] Deep links (`appUrlOpen` / intent filters)

### Funcionalidades críticas

- [ ] Push notifications admin (`PushNotificationsBootstrap`)
- [ ] Presença facial (se Unidade habilitado) — face-api carrega sob demanda
- [ ] Safe areas: inset por componente (`pt-safe` / `pb-safe` em headers e nav; não no `body`)
- [ ] Modais lazy: criar aluno/instrutor via quick create

### Build web (não regredir)

- [ ] `pnpm build` sem erros
- [ ] PWA instala e atualiza (`PWAUpdater`)
- [ ] Landing pública e admin CRM acessíveis no browser
- [ ] Analytics Vercel presentes apenas no web

### Android release

- [ ] `minifyEnabled` + `shrinkResources` sem crash no boot
- [ ] Firebase/Capacitor plugins após ProGuard (push, câmera, splash)
- [ ] `android/app/src/main/assets/public/` não versionado no git

## Arquitetura de code-splitting

```
AppRouter (lazy rotas)
  └── Shells (Financeiro, Membros, …) — lazy por aba
        └── Layout — sidebar desktop omitida no nativo
              └── MobileBottomNav (chunk próprio)
```

Libs pesadas carregadas sob demanda:

| Lib | Gatilho |
|-----|---------|
| face-api | Presença / FaceID |
| Konva + fontes fight card | Editor de card de luta |
| jspdf / xlsx | Export de tarefas / certificados |
| StudentRegistration | Portal do aluno |

## Backend — queries otimizadas

- `listByCTPaginated`: paginação real via índice `by_ct` (sem filtros complexos)
- `enrichStudentsListBatch`: pagamentos em batch por Unidade
- `getDashboardStats` / `getSidebarFinanceSummary` / `getLateStats`: sem `.collect()` de todos os payments
- Índice `by_public_invite_token` em lookups de token público
- `users.by_verification_token` no schema

## Referências no código

- `src/lib/platform.ts` — `isNativeApp()`, `isNativeBuild()`
- `scripts/build-native.mjs` — flag de build
- `src/components/layout/MobileBottomNav.tsx` — navegação inferior
- `convex/lib/lateMonthlyPayments.ts` — helpers de inadimplência
- `convex/lib/studentAvatar.ts` — enriquecimento de avatar
