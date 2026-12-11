# FlowOS — Monorepo

> **Ecossistema de aplicativos SaaS** para gestão de negócios, rastreamento veicular e academia.
> Stack: Flutter (multi-flavor PWA + Mobile), Node.js (Express + PostgreSQL + PostGIS), Next.js.

---

## 📦 Estrutura do Repositório

```
fgaos/
├── frontend/          → Flutter multi-flavor (BarberFlow, SentinelaGPS, GrillFlow, FitFlow, Admin)
├── servidor/          → Backend Node.js (API REST + Traccar + PostgreSQL)
├── pagina/            → Landing page (Next.js)
├── grillflow-csharp/  → GrillFlow desktop .NET (PDV Windows)
├── dashboard-csharp/  → Dashboard nativo .NET/WPF (build/deploy — ver abaixo)
├── infra/             → Configurações de infraestrutura Firebase e Google Services
├── docs/              → Documentação, manuais e templates do negócio
├── arquivos/          → Arquivos operacionais diversos
└── .github/workflows/ → CI/CD (GitHub Actions → deploy Vercel + VPS)
```

---

## 🚀 Como Iniciar

```bash
# Abre o dashboard nativo (Windows)
cd dashboard-csharp/src/FgaDashboard.App
dotnet run
```

O dashboard nativo permite:
- Rodar qualquer flavor do Flutter (Android, Web, Desktop)
- Fazer build e deploy para Vercel
- Gerar APKs e AABs de produção

---

## 📱 Flavors do Flutter

| Flavor | Arquivo | Descrição |
|---|---|---|
| `barberflow` | `lib/main_barber.dart` | AgendaOS — barbearias e salões |
| `tracker` | `lib/main_tracker.dart` | SentinelaGPS — rastreamento veicular |
| `grillflow` | `lib/main_grillflow.dart` | GrillFlow — gestão de restaurantes |
| `fitflow` | `lib/main_fitflow.dart` | FitFlow — academia e artes marciais |
| `admin` | `lib/main_admin.dart` | FGA Admin — painel administrativo interno |
| `triforce` | `lib/main_alinhamento.dart` | Triforce - planejamento e negócios |
| `autoflow` | `lib/main_autoflow.dart` | AutoFlow - revendas |
| `financeiro` | `lib/main_financeiro.dart` | Planejamento financeiro |
| `cerebro` | `lib/main_cerebro.dart` | Segundo Cérebro |

---

## 🖥️ Backend (`servidor/`)

API REST Node.js com Express. Ver [`servidor/README.md`](./servidor/README.md) para detalhes.

- **Banco:** PostgreSQL 15 + PostGIS (container Docker na VPS)
- **Rastreamento:** Traccar (container Docker na VPS)
- **Deploy:** automático via GitHub Actions ao push na branch `main`

---

## 🌐 Deploy

| App | Plataforma | Trigger |
|---|---|---|
| AgendaOS, SentinelaGPS, GrillFlow, FitFlow, Admin e Triforce (Web) | Vercel | `deploy-frontend.yml`: validação e builds dos produtos afetados |
| Backend (VPS) | SSH | Push `main` → workflow `deploy-server.yml` |

---

## 🧰 Pré-requisitos

- Flutter SDK: versão fixada em [`frontend/.flutter-version`](frontend/.flutter-version)
- Node.js para CI: versão fixada em [`.node-version`](.node-version)
- Docker + Docker Compose (na VPS)
- Vercel CLI (instale manualmente: `npm i -g vercel`)
- .NET SDK 8 (para rodar/compilar o dashboard nativo em `dashboard-csharp/`)

## Desenvolvimento e publicação

- Frontend: `cd frontend`, `flutter pub get --enforce-lockfile`, `flutter analyze --no-fatal-infos --no-fatal-warnings` e `flutter test`.
- Backend: `cd servidor`, `npm ci` e `npm test`. Os testes de integração precisam de bancos isolados e são executados separadamente.
- Automações do monorepo: `node --test scripts/ci/tests/*.test.mjs` na raiz.
- Pull requests validam o código e geram builds web, sem publicar. Push em `main` publica somente após as validações.
- A API usa o lockfile, verifica `/health` e tenta restaurar o código e as dependências anteriores se falhar. Traccar, Nginx e migrações de comunicação possuem workflow manual separado.

Configuração dos produtos, limites da seleção de builds e operação: [docs/MONOREPO.md](docs/MONOREPO.md).
