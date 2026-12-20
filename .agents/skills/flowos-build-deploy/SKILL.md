---
name: flowos-build-deploy
description: Build e publicação do FlowOS - Flutter web, APK/AAB, página Next.js e API - por GitHub Actions ou pelo dashboard nativo Windows (central/). Use sempre que for compilar, publicar, criar opção de build ou descobrir por que algo não foi ao ar.
---

# Deploy e Execução no FlowOS

O projeto FlowOS possui múltiplos clientes (App Flutter e Web/Next.js). A orquestração das tarefas
é feita pelo dashboard nativo Windows/.NET em `central/src/FgaDashboard.App/` — o antigo
CLI bash (`run.sh`) e o painel Node.js gêmeo (`dashboard/`) foram removidos; não recrie nenhum
dos dois.

## O que publica cada parte

| Parte | Workflow | Gatilho |
|---|---|---|
| API (`servidor/`) | `deploy-server.yml` | push em `main` |
| Página (`pagina/`) | `deploy-pagina-vercel.yml` | push em `main` |
| Flutter web (subdomínios) | `deploy-unified-vercel.yml` | 03:00 de Brasília, se `frontend/` mudou, ou manual |
| Flutter web (projetos separados) | `deploy-frontend.yml` | manual |
| APKs | `build-*-apk.yml` | manual |

Push em `frontend/` não publica o app web na hora: só roda análise e testes (`flutter-ci.yml`). Antes de dizer que algo foi ao ar, confira a
execução com `gh run list`. Disparar um workflow de publicação exige pedido do Gabriel.

## Onde mexer no dashboard nativo

- `Services/CatalogService.cs` — catálogo de módulos/ações exibido na tela inicial (label, ícone, quais ações aparecem por módulo).
- `Services/ModuleConfig.cs` — metadados fixos por flavor Flutter (entrypoint, nome do flavor Android, projeto/ID Vercel, título/ícone web).
- `Services/Actions/FlutterActions.cs` — `run` (device web/mobile/windows), `apk`, `aab`, `windows` (build executável desktop).
- `Services/Actions/VercelActions.cs` — `deploy`/`deploy-only` (build web + `vercel deploy --prebuilt`), incluindo o caso especial do FitFlow (pacote prebuilt roteado por `/api`, `/auth`, `/uploads`).
- `Services/Actions/PublishService.cs` — publicação de APKs white-label em `/baixar` + OTA.

Ao criar uma nova opção de build/deploy: adicione a ação em `CatalogService.cs`, garanta que o
flavor tem entrada em `ModuleConfig.cs`, e implemente a lógica no serviço de ação correspondente.
Rode `dotnet build` dentro de `central/src/FgaDashboard.App/` para validar antes de
considerar a tarefa concluída — não há SDK Flutter/dotnet em todo ambiente, mas quando disponível,
sempre compile de verdade em vez de só revisar o C# visualmente.

**Vercel obrigatório para deploy**: `deploy`/`deploy-only` exigem um `VercelProjectId` real em
`ModuleConfig.cs` (não invente um nem reaproveite o de outro flavor — isso sobrescreveria o
deploy de produção de outro produto). Sem projeto Vercel criado, inclua só as ações que não
dependem dele (`run`, `apk`, `aab`, `windows`) no catálogo até o projeto existir.

**Flavor Android nativo obrigatório para `apk`/`aab`**: essas ações rodam
`flutter build apk/appbundle --flavor <flavor>`, que exige um bloco de product flavor em
`frontend/android/app/build.gradle.kts` + `frontend/android/app/src/<flavor>/` + entrada
correspondente em `google-services.json`. Sem isso, a build falha no Gradle.

### Flutter (Mobile)
- Build APK: `flutter build apk --release --flavor <flavor> -t lib/main_<flavor>.dart` (dentro de `frontend/`). O APK fica em `build/app/outputs/flutter-apk/`; o dashboard nativo copia o resultado para a Área de Trabalho.
- Build AAB: mesmo padrão, com `build appbundle`, para a Play Store.

### 📦 Versionamento Móvel Dinâmico
- `FlutterActions.GetBuildNumberAsync` (`central/`) calcula o `versionCode` (`--build-number`) com base no número total de commits do repositório Git:
  ```bash
  git rev-list --count HEAD
  ```
- Esse valor dinâmico sobrescreve a versão estática do `pubspec.yaml`:
  ```bash
  flutter build appbundle --flavor "$flavor" -t "$target_file" --build-number="$build_number"
  ```
- Se houver rejeição de build na Play Store por versão conflitante (ex.: build gerado na mesma branch sem commits novos), instrua o usuário a fazer um novo commit para incrementar a contagem, ou passar `--build-number` manualmente numa build direta pelo terminal.

### Next.js (Web/Landing Page)
- A landing page fica no diretório `pagina`.
- Para rodar: `cd pagina && npm run dev`, ou a ação "Dev server" do módulo "Site (Next.js)" no dashboard nativo.
