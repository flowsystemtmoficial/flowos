# admin_react — Painel Admin (Legado)

> ⚠️ **Status: LEGADO — não está em desenvolvimento ativo.**

Este projeto foi o painel administrativo original do ecossistema FlowOS, construído com **React + Vite + Convex** e empacotado para mobile com **Capacitor**.

## Por que está aqui?

O painel foi substituído pela tela de Admin do **Flutter** (`frontend/lib/main_admin.dart`), que unificou toda a gestão numa única codebase multi-flavor.

## O que fazer com ele?

- **Não fazer deploy** deste projeto em produção
- Manter como referência histórica de lógica de negócio e componentes React
- Se precisar consultar alguma tela ou lógica, os fontes estão em `src/`

## Stack original

- React 18 + TypeScript + Vite
- Convex (backend-as-a-service, substituído por PostgreSQL)
- Capacitor (Android/iOS wrapping)
- TailwindCSS + shadcn/ui
