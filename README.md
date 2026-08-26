# FlowOS — Monorepo

> **Ecossistema de aplicativos SaaS** para gestão de negócios, rastreamento veicular e academia.
> Stack: Flutter (multi-flavor PWA + Mobile), Node.js (Express + PostgreSQL + PostGIS), Next.js.

---

## 📦 Estrutura do Repositóriosss

```
fgaos/
├── frontend/          → Flutter multi-flavor (BarberFlow, SentinelaGPS, GrillFlow, FitFlow, Admin)
├── servidor/          → Backend Node.js (API REST + Traccar + PostgreSQL)
├── pagina/            → Landing page (Next.js)
├── admin_react/       → Painel admin legado (React + Convex) — ver README interno
├── infra/             → Configurações de infraestrutura Firebase e Google Services
├── docs/              → Documentação, manuais e templates do negócio
├── arquivos/          → Arquivos operacionais diversos
├── .github/workflows/ → CI/CD (GitHub Actions → deploy Vercel + VPS)
└── run.sh             → CLI de inicialização rápida (ver abaixo)
```

---

## 🚀 Como Iniciar

```bash
# Inicia o menu interativo do FlowOS CLI
./run.sh
```

O `run.sh` permite:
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
| AgendaOS (Web) | Vercel | Push `main` → workflow `deploy-barberflow-vercel.yml` |
| SentinelaGPS (Web) | Vercel | Push `main` → workflow `deploy-tracker-vercel.yml` |
| GrillFlow (Web) | Vercel | Push `main` → workflow `deploy-grillflow-vercel.yml` |
| Admin (Web) | Vercel | Push `main` → workflow `deploy-admin-vercel.yml` |
| Backend (VPS) | SSH | Push `main` → workflow `deploy-server.yml` |

---

## 🧰 Pré-requisitos

- Flutter SDK ≥ 3.22
- Node.js ≥ 18 (via NVM)
- Docker + Docker Compose (na VPS)
- Vercel CLI (instalado automaticamente pelo `run.sh`)
