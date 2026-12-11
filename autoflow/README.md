# AutoFlow

SaaS multi-tenant para gestão de revenda de veículos: estoque, custos, consulta FIPE, vendas parceladas, cobrança e dashboard financeiro.

## Stack

- **Frontend:** React 19, Vite, Tailwind CSS 4, shadcn/ui, Wouter
- **Backend:** [Convex](https://convex.dev) (queries, mutations, crons, HTTP)
- **Deploy:** Vercel + Convex Cloud

## Pré-requisitos

- Node.js 20+
- pnpm
- Conta Convex

## Setup local

```bash
pnpm install
cp .env.example .env.local
# Preencha VITE_CONVEX_URL e configure variáveis no dashboard Convex (npx convex dev)
npx convex dev
pnpm dev
```

A aplicação abre em `http://localhost:3000`.

## Scripts

| Comando | Descrição |
|---------|-----------|
| `pnpm dev` | Servidor Vite (porta 3000) |
| `pnpm build` | Build de produção |
| `pnpm typecheck` | TypeScript (frontend + Convex) |
| `pnpm check` | Biome (format + lint) |
| `pnpm check:all` | Biome + ESLint Convex + typecheck |
| `pnpm test` | Vitest (libs de negócio) |
| `npx convex dev` | Backend Convex em desenvolvimento |
| `npx convex deploy` | Deploy Convex (produção) |

## Variáveis de ambiente

Veja [`.env.example`](.env.example). Variáveis do Convex (`SUPER_ADMIN_PASSWORD`, `RESEND_API_KEY`, etc.) são configuradas no dashboard Convex ou em `.env.local` durante `convex dev`.

## Arquitetura

```
convex/          Backend (schema, funções, lib/)
src/
  pages/         Rotas da app e painel /admin
  components/    UI por domínio (vehicles, home, crm…)
  hooks/         Auth, contexto CT, tema
  lib/           Utilitários frontend
```

- **App tenant:** dashboard, veículos, clientes, integrações
- **Painel admin (`/admin`):** CRM, validação de produto, backup, calendário editorial

## Documentação adicional

- [Integração FIPE](docs/FIPE_INTEGRATION.md)
- [Convex README](convex/README.md)

## Segurança

- Defina `SUPER_ADMIN_PASSWORD` no Convex (obrigatório; sem fallback no código)
- Não commite `.env` ou `.env.local`
- Use `npx convex dev` em desenvolvimento; `npx convex deploy` apenas em produção

## Evolução da autenticação

Hoje o app usa sessões customizadas (`sessions` + token no cliente). Para eliminar `token` em cada `useQuery`, avalie migração gradual para [Convex Auth](https://docs.convex.dev/auth) com `ctx.auth.getUserIdentity()` e custom functions (`convex/lib/customFunctions.ts`).
