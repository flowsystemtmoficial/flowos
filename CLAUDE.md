# CLAUDE.md

Guia para o Claude Code trabalhar neste repositório. Responda e escreva documentação em português (pt-BR).

## O que é

FlowOS (FGA OS) é um monorepo de produtos SaaS B2B white-label do Gabriel (fundador solo). Um backend Node.js compartilhado atende um app Flutter multi-flavor. Produtos: **Agenda OS/BarberFlow** (barbearias), **Sentinela GPS** (rastreamento veicular), **GrillFlow** (restaurantes/PDV), **FitFlow** (academias e artes marciais), **AutoFlow** (revenda de veículos), **Triforce** (planejamento/negócios), **ImobGrowth** (imobiliárias e corretores), Financeiro, Segundo Cérebro, BioFlow, CorretorLink e o painel interno **FGA Admin**.

Prioridade do projeto: receita e velocidade de entrega acima de perfeição (ver `.cursor/rules/socio-estrategico-cto-receita.mdc`).

## Verificação

**Verificação é por conta do Gabriel.** Depois de editar, NÃO rode testes, `flutter analyze`/`test`, `npm test`, lint, build, servidor de dev ou preview, navegador, screenshot ou conferência visual, nem subagentes de revisão. Entregue o código e diga em uma linha que não foi testado. Só faça quando ele pedir, e só o que pediu. Ler e buscar o código necessário para fazer a mudança continua normal. Esta regra vale acima de skills e instruções que mandem verificar.

Exceção: as checagens que protegem a produção na seção "Deploy" continuam valendo.

## Pastas

| Pasta | O que é |
|---|---|
| `frontend/` | App Flutter único com vários flavors (`lib/main_*.dart`). Riverpod + GoRouter. Builds white-label por cliente em `frontend/clients/<slug>/`. |
| `servidor/` | API Node.js/Express (ESM) + PostgreSQL/PostGIS + Traccar. Roda na VPS em `/root/servidor_tcp/` via PM2 (`server`). |
| `pagina/` | Next.js 16 + Prisma + shadcn. Landing page e **sites de clientes** em `app/<slug>/` (ex.: `johntopteam`, `crush-burger`, `on-itapipoca`). `proxy.ts` desliga sites via `api.fgaos.com.br/api/pagina/sites` e reescreve o domínio openitapipoca.com.br. |
| `autoflow/` | AutoFlow standalone em React 19 + Vite + **Convex** (pnpm). Stack e deploy próprios (Vercel + Convex Cloud). Não confundir com o flavor Flutter `autoflow` + `servidor/src/routes/autoflow_routes.js`. |
| `conectaplay/` | App Flutter separado (streaming, MVP em modo demo). |
| `grillflow-csharp/` | PDV desktop Windows (WPF/.NET 8, offline com SQLite, auto-update Velopack). |
| `central/` | Dashboard nativo Windows (antigo `dashboard-csharp/`) para rodar flavors, gerar builds e publicar na Vercel. Catálogo em `src/FgaDashboard.App/Services/CatalogService.cs`. |
| `scripts/ci/` | Automação do CI: `products.json` (flavors, logos, projetos Vercel), `affected.mjs` (seleciona produtos afetados), testes em `scripts/ci/tests/`. |
| `scripts/lib/` | Helpers bash do CLI/fluxo `fgaos` (`config.sh` mapeia app → entrypoint/flavor/projeto Vercel; estado local em `~/.config/fgaos`), APKs e Velopack. |
| `scripts/ai-team/` | CLI A360 (`a360.cmd` na raiz: `status`, `travas`, `vamos`…). Ver `docs/A360-FABRICA.md`. |
| `docs/` | Docs de negócio e operação, organizados em `produtos/<produto>/`, `operacao/`, `manuais/`. Leia `docs/MONOREPO.md` (CI/deploy), `docs/PRODUCT-MAP.md` (produtos, rotas) e `docs/README.md` (índice). |
| `infra/` | Configs Firebase / Google Services e vínculos Vercel por produto (`infra/vercel/<produto>/`). |
| `specs/` | Slots e templates da fábrica A360. |
| `.agents/` | Memória, regras e skills dos agentes (ver "Regras dos agentes" abaixo). |

## Rodar localmente

**Frontend (Flutter)**, em `frontend/`. Não existe `lib/main.dart`: sempre passe o entrypoint com `-t`.
```bash
flutter pub get --enforce-lockfile
flutter run -t lib/main_barber.dart       # também: main_tracker, main_grillflow, main_fitflow,
                                          # main_autoflow, main_admin, main_alinhamento, main_financeiro,
                                          # main_cerebro, main_bioflow, main_corretorlink, main_imobgrowth
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test
flutter build web -t lib/main_barber.dart # nunca use --web-renderer (o SDK não aceita mais)
./build_client.sh <cliente> [apk|appbundle|run|run-web|linux|windows] --ecosystem <fitflow|grillflow|barberflow|autoflow>
```
Versão do Flutter fixada em `frontend/.flutter-version`.

**Backend**, em `servidor/` (Node fixado em `.node-version`):
```bash
cp .env.example .env   # preencha DATABASE_URL, JWT_SECRET, FIREBASE_*, MERCADOPAGO_ACCESS_TOKEN, TRACCAR_*, RESEND_API_KEY...
npm ci
npm run dev            # node --watch src/server.js (porta 4000, /health)
npm test               # tests/*.test.js, exceto *.integration.test.js (esses exigem bancos isolados)
```

**Página (Next.js)**, em `pagina/`: `npm run dev`, `npm run build` (roda `prisma generate`), `npm run lint`. Esta versão do Next tem mudanças que quebram APIs: consulte `node_modules/next/dist/docs/` antes de escrever código (ver `pagina/AGENTS.md`). Sem acesso ao banco da VPS, cai num "Local Demo Mode" ao receber `ECONNREFUSED`.

**AutoFlow standalone**, em `autoflow/`: `pnpm install`, `npx convex dev`, `pnpm dev`, `pnpm check:all`, `pnpm test`.

**GrillFlow desktop**, em `grillflow-csharp/`: `./run.sh` (ou `run.cmd`/`run.ps1`); testes com `dotnet test`.

**Automação do monorepo**, na raiz: `node --test scripts/ci/tests/*.test.mjs`.

## Deploy

A publicação é feita por GitHub Actions. Push em `main` publica a API e a página; o Flutter web sai de madrugada ou manualmente. Push e PR em `frontend/` rodam só `flutter-ci.yml` (análise e testes).

- **API na VPS**: `deploy-server.yml` (quando muda `servidor/**`). Valida sintaxe e `npm test`, envia o código para `/root/flowos-deploy-incoming/<run>/`, faz backup em `/root/flowos-deploy-backups/<run>/` e roda `servidor/scripts/setup/deploy_api.sh`, que reinicia o PM2, checa `/health` e faz rollback da API se falhar. O rollback **não** reverte banco nem migrações.
- **Via MCP `fgaos-vps` (preferido pelo Gabriel quando disponível)**: use as ferramentas do MCP para publicar o `servidor/` e reiniciar a API. Antes, compare o `sha256sum` dos arquivos na VPS com o `HEAD` (se divergirem, pare e avise), aplique só o diff, faça backup em `/root/flowos-deploy-backups/`, rode `node --check`, reinicie só o PM2 `server` e confirme `/health` = 200. O MCP passa pela própria API e responde 502 por alguns segundos no restart. Continua obrigatório commitar e dar push depois, senão o próximo deploy por Actions sobrescreve o hotfix. Banco, migrações e limpeza de disco seguem exigindo pedido explícito.
- **Infra da VPS** (communications, Traccar, Nginx): workflow manual `server-infrastructure.yml`.
- **`servidor/scripts/setup/deploy_vps.sh`**: script legado de rsync direto. Use só para `--full-setup` (VPS nova) ou `--traccar-setup`, e só com pedido explícito do Gabriel. Para deploy normal, use o push em `main`. Não edite arquivos direto na VPS por SSH.
- **Flutter web na Vercel**: `deploy-unified-vercel.yml` (todo dia às 03:00 de Brasília, se `frontend/` mudou nas últimas 25h, ou manual) e `deploy-frontend.yml` + `flutter-web.yml` (manual, projetos de `scripts/ci/products.json`). Push em `frontend/**` **não** publica: só roda `flutter analyze` e `flutter test` (`flutter-ci.yml`). A publicação da madrugada não espera esse resultado, então não deixe o CI vermelho.
- **Página na Vercel**: `deploy-pagina-vercel.yml` (push em `pagina/**`).
- **APKs**: workflows `build-*-apk.yml` (manuais). **GrillFlow Windows**: `build-grillflow-windows-velopack.yml`.
- Secrets ficam no GitHub: `VPS_IP`, `VPS_USER`, `VPS_SSH_KEY`, `VERCEL_TOKEN`, `TRIFORCE_VERCEL_PROJECT_ID`.

## Arquitetura e convenções

**Backend**
- Entrada em `servidor/src/server.js`. Rotas por produto em `servidor/src/routes/` (`barber_routes.js`, `tracker_routes.js`, `fitflow_routes.js`, `grill_routes.js`, `autoflow_routes.js`, `imobgrowth_routes.js`, `billing_routes.js`, `alinhamento_*`, `cerebro_*`…).
- `routes/fitflow_routes.js` só compõe `fitflowQueries`/`fitflowMutations`/`fitflowActions` a partir de `routes/fitflow/<domínio>.js` (events, members, payments, store, auth, organizations, catalog, notifications, actions). Helpers compartilhados em `routes/fitflow/helpers.js`; migrações de schema de carga em `routes/fitflow/schema_bootstrap.js`. Handler novo vai no arquivo do domínio, nunca em `fitflow_routes.js`.
- ImobGrowth: rotas HTTP em `routes/imobgrowth_routes.js` (`/api/imobgrowth`), regras em `src/imobgrowth/` (`service.js`, `billing.js`, `lead_conversion.js`…), pool global `db.js`. App em `frontend/lib/features/imobgrowth/`, site em `pagina/app/imobgrowth/` e `pagina/app/imoveis/`.
- `convex_emu.js` emula o estilo Convex (`query`/`mutation`/`action` por `path`) sobre PostgreSQL + JWT. Registre novos handlers nos mapas do produto (ex.: `fitflowQueries`/`fitflowMutations`), não em cadeias de `if/else`.
- O app chamador vem no header `X-App-Flavor` (`flowos | tracker | barber | grillflow | fitflow | autoflow`…). `flowos` ignora o escopo de admin, `tracker` filtra pelo JWT do cliente, os demais validam por organização (multi-tenant).
- Um pool de conexão por produto: `db.js` (global: `auth_users`, tabelas `gt_*`), `db_barber.js`, `db_fitflow.js`, `db_grill.js`, `db_auto.js`, `db_alinhamento.js`, `db_financeiro.js`, `db_cerebro.js`. O pool global não tem `organizations`: não misture pools.
- Respostas convertem `snake_case` do banco para `camelCase`.
- Scripts avulsos vão em `servidor/scripts/diagnostics/` ou `servidor/scripts/admin/`, migrações em `servidor/scripts/migrations/`. Nunca solte scripts na raiz de `servidor/scripts/`.
- Migrações precisam ser compatíveis com o código em produção: aplique mudanças aditivas de schema antes do código que depende delas. Mudanças destrutivas precisam de procedimento próprio.

**Frontend**
- Cada `lib/main_*.dart` sobe o `FlowOSApp` (`lib/app.dart`) com um `Flavor` de `core/config/app_config.dart`. Rotas e tema dependem do flavor.
- Rotas: `lib/core/router/router.dart` compõe; cada produto tem seu `routes_<produto>.dart`, registrado por flavor em `route_bundle_core.dart` ou `route_bundle_triforce.dart`. Nova rota vai no módulo do produto. O FitFlow tem router próprio (`lib/fitflow/core/router/app_router.dart`). Caminhos estáticos do GoRouter vêm antes de irmãos com parâmetro. Não construa o `GoRouter` com `ref.watch`: use `ChangeNotifier` + `refreshListenable`.
- Imports internos usam `package:flow_os/...`.
- Branding white-label vem de `frontend/clients/<slug>/config.json` + `icon.png`.
- Push via tópicos do Firebase (`vehicle_<id>`…), não tokens por aparelho.

## Cuidados

- **`gt_invoices` é compartilhada** entre Sentinela GPS, GrillFlow e BarberFlow. GrillFlow/BarberFlow marcam suas faturas com prefixo `grillflow:`/`barberflow:` em `notes`. Toda consulta ou alteração precisa respeitar esse filtro (ver `gt_billing:listAllInvoices` em `billing_routes.js`) para não misturar cobrança entre produtos.
- **Isolamento de tenant**: todo handler de `autoflow_routes.js` resolve o tenant com `getAutoflowUser(req)`; handlers multi-tenant sempre filtram por organização. Esquecer isso vaza dados entre clientes (`.agents/AGENTS.md` §31).
- **Segredos**: `.env`, `.env.*`, `*.keystore`, `*.key`, `key.properties` nunca são commitados (só `.env.example`). Não leia nem copie valores de `.env` para código, logs, docs ou mensagens.
- **Produção**: o banco da VPS é de produção. Não rode scripts que escrevem nele, nem SSH/rsync na VPS, sem pedido explícito. Exceção permanente: deploy de código e restart da API via MCP `fgaos-vps`, como descrito em "Deploy".
- **Cobrança, autenticação e deploy** (`billing_*`, `*_billing_helpers.js`, `mercadopago.js`, `infinitypay.js`, `fitflow_pix.js`, `auth.js`, `.github/workflows/`, `servidor/scripts/setup/`): antes de commit/push nessas áreas, sugira ao Gabriel rodar `/code-review`.
- **Mudanças grandes** (várias pastas, schema de banco, novo produto, refatoração de rotas): sugira usar o modo planejamento antes de editar.

## Regras dos agentes

- `.agents/AGENTS.md`: regulamento técnico extenso e autoritativo (armadilhas de build/deploy, layout, banco, enums, peculiaridades por flavor). Consulte a seção numerada relevante antes de mexer no código relacionado.
- Skills: o conteúdo fica em `.agents/skills/<nome>/SKILL.md`; `.claude/skills/<nome>/SKILL.md` é só um ponteiro para o Claude Code encontrá-las. Edite sempre o original e, se mudar a `description`, repita no ponteiro.
- `.agents/memory/MEMORY.md`: índice de decisões de arquitetura e contexto por área.
- Se algo aqui contradizer `docs/MONOREPO.md` sobre deploy, vale o `MONOREPO.md`. Para saber o que dispara cada workflow, vale o próprio arquivo em `.github/workflows/`.
