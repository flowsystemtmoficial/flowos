# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Repository overview

FlowOS (FGA OS) is a monorepo of white-label B2B SaaS products sharing one Node.js backend and one Flutter multi-flavor frontend. Products: **BarberFlow/Agenda OS** (barbershops), **SentinelaGPS** (vehicle GPS tracking), **GrillFlow** (restaurant/PDV), **FitFlow** (gyms/martial arts), and an internal **FGA Admin** panel.

```
fgaos/
├── frontend/          Flutter multi-flavor app (5 flavors, one codebase)
├── servidor/          Node.js/Express backend (REST API + Traccar + PostgreSQL)
├── pagina/             Next.js marketing/landing site
├── grillflow-csharp/  GrillFlow desktop PDV, WPF/.NET 8 (Windows)
├── infra/             Firebase / Google Services configs
├── docs/               Business docs, manuals, templates
└── .agents/            Agent memory + skills (see below)
```

`run.sh` at the repo root is the interactive CLI for local dev, builds, and Vercel deploys — start there for anything Flutter-related.

## Commands

### Frontend (Flutter, in `frontend/`)

There is no single `lib/main.dart` — every flavor has its own entrypoint, and it **must** be passed with `-t`:

```bash
flutter pub get
flutter run -t lib/main_barber.dart        # Agenda OS / BarberFlow
flutter run -t lib/main_tracker.dart       # SentinelaGPS
flutter run -t lib/main_grillflow.dart     # GrillFlow
flutter run -t lib/main_fitflow.dart       # FitFlow
flutter run -t lib/main_admin.dart         # FGA Admin

flutter analyze                             # lint (flutter_lints)
flutter build web -t lib/main_barber.dart   # web build (never pass --web-renderer; the SDK no longer accepts it)
flutter build apk --split-per-abi --flavor tracker -t lib/main_tracker.dart --release
```

There are no widget/unit tests in `frontend/test`. White-label client builds go through `./build_client.sh <client_name> [apk|appbundle|run|run-web|linux|windows] --ecosystem <fitflow|grillflow|barberflow>` (per-client branding pulled from `frontend/clients/<slug>/config.json`). Prefer `./run.sh` (repo root) for interactive/menu-driven flavor runs, builds, and Vercel deploys.

### Backend (Node.js, in `servidor/`)

```bash
cd servidor
cp .env.example .env      # fill in DATABASE_URL, JWT_SECRET, FIREBASE_*, MERCADOPAGO_ACCESS_TOKEN, TRACCAR_*, RESEND_API_KEY
npm install
node src/server.js        # or: npm start
npm run dev                # node --watch
```

No test suite or lint script is defined in `servidor/package.json`. VPS provisioning scripts live in `servidor/scripts/setup/` (`00_master_setup.sh` … `05_setup_traccar.sh`); diagnostic/admin one-offs go in `servidor/scripts/diagnostics/` and `servidor/scripts/admin/` — never add loose scripts to the root of `servidor/scripts/`.

### Landing page (Next.js, in `pagina/`)

```bash
cd pagina
npm run dev
npm run build   # runs `prisma generate` first
npm run lint
```

### GrillFlow desktop (C#/.NET, in `grillflow-csharp/`)

```bash
cd grillflow-csharp
./run.sh                      # or run.cmd / run.ps1 on Windows
./run.sh publish -Slug braga -Version 1.0.0   # portable build
./run.sh pack -Slug braga -Version 1.0.0      # installer + Velopack auto-update
```
Unit tests live in `grillflow-csharp/tests/GrillFlow.Core.Tests` (run via `dotnet test`).

## Architecture

### Multi-flavor Flutter frontend

One Flutter codebase serves five products via **flavors**, each with its own entrypoint under `frontend/lib/main_*.dart` that boots the shared `FlowOSApp` (`lib/app.dart`) with a different `Flavor` in `core/config/app_config.dart`. Routing (`lib/core/router/router.dart`, GoRouter) and theming branch on this flavor. Feature code is split by product under `lib/features/` (e.g. `grillflow/`, plus flavor-scoped subtrees like `lib/fitflow/`, `lib/barberflow/`) alongside shared `lib/core/`. State is Riverpod (`flutter_riverpod`).

Key conventions (see `.agents/AGENTS.md` for the full, authoritative list — it's long and covers many hard-won fixes):
- Settings/profile routes differ per flavor (`/admin/perfil` for fitflow, `/admin/settings` for flowos, `/grillflow/configuracoes` for grillflow, `/settings` otherwise) — check `FlowCommandCenterHeader` before adding routes.
- Static GoRouter paths must be declared before dynamic-parameter siblings at the same depth, or the param swallows the literal.
- Never build the `GoRouter` off `ref.watch` directly; use a `ChangeNotifier` + `refreshListenable` bridging Riverpod auth state.
- White-label branding (`frontend/clients/<slug>/config.json` + `icon.png`) drives app name/colors/package id per client build.

### Backend: single Express API, multi-tenant by header

`servidor/src/server.js` is the entrypoint. All apps share this one API; the calling app is identified by an `X-App-Flavor` header (`flowos | tracker | barber | grillflow | fitflow`) — `flowos` bypasses admin scoping, `tracker` filters by client JWT, everything else validates by organization (multi-tenant).

- Route modules live in `servidor/src/routes/` (`barber_routes.js`, `tracker_routes.js`, `fitflow_routes.js`, `grill_routes.js`, `billing_routes.js`, …), dispatched through `convex_emu.js` — a **Convex-style query/mutation/action emulator backed by PostgreSQL** (this project migrated off real Convex/Clerk to Postgres + JWT auth; the `path`-based `query`/`mutation`/`action` calling convention was kept). New handlers get registered in per-product `Queries`/`Mutations` maps (e.g. `fitflowQueries`/`fitflowMutations`), not `if/else` chains.
- Database access is split across **separate connection pools per product**: `db.js` (global: `auth_users`, `gt_*` tracker tables), `db_barber.js` (BarberFlow: `organizations`, `members`, `services`), `db_fitflow.js`, `db_grill.js`. The global pool has no `organizations` table — don't cross pools.
- `traccar_webhook.js` / `traccar_commands.js` integrate with a Traccar container for GPS devices (GT06/J16 protocol); tracker status lifecycle is `estoque → configurado → instalado`, and device state is `online | sleeping | offline`.
- Backend responses convert `snake_case` DB columns to `camelCase` for the Flutter clients.
- Deploy is **fully automated via GitHub Actions on push to `main`** (`deploy-server.yml`); manual SSH/rsync edits to the VPS are prohibited — edit locally and let the pipeline (and `04_run_migrations.sh`) apply it. Backend source is mirrored on the VPS at `/root/servidor_tcp/`.

### Other pieces

- `pagina/` (Next.js + Prisma + Radix/shadcn) is the marketing site; local dev without VPS DB access falls back to a mocked "Local Demo Mode" on `ECONNREFUSED`.
- `grillflow-csharp/` is a native Windows PDV client (WPF, offline-capable via local SQLite in `GrillFlow.Offline`) that talks to the same `grill:*` API and self-updates via Velopack from `https://api.fgaos.com.br/desktop/grillflow/<slug>/`.
- Push notifications use Firebase Cloud Messaging **topics** (`vehicle_<id>`, etc.), not per-device tokens.

## Agent memory and rules

This repo maintains its own agent-memory system, independent of Claude Code's — read it before making non-trivial changes:
- `.agents/AGENTS.md` — the authoritative, extensive technical rulebook (build/deploy pitfalls, layout invariants, DB/enum gotchas, per-flavor quirks). Consult the relevant numbered section before touching related code.
- `.agents/memory/MEMORY.md` — index into `.agents/memory/*.md` for architecture decisions, user/project context, and deploy workflow per scope (backend vs. frontend).
- `.cursor/rules/socio-estrategico-cto-receita.mdc` — product/business-prioritization framing for this solo-founder project (revenue and shipping speed over gold-plating); mostly relevant to strategic/product discussions rather than code changes.
