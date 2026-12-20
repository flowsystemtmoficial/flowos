---
name: flowos-new-feature
description: Checklist para criar uma nova tela, rota, aba ou feature no FlowOS (app Flutter e handler do backend). Use sempre que for adicionar ou mover telas, rotas GoRouter ou endpoints de um produto.
---

# Criando novas features no FlowOS

## 1. Tela
- Crie em `frontend/lib/features/<produto>/presentation/`. O FitFlow fica em `frontend/lib/fitflow/features/`.
- Imports internos usam `package:flow_os/...`.
- Para o visual, siga a skill `flowos-ui-guidelines`.

## 2. Rota
- A rota vai em `frontend/lib/core/router/routes_<produto>.dart`, nunca em `router.dart`, que só compõe.
- O FitFlow tem router próprio: `frontend/lib/fitflow/core/router/app_router.dart`.
- Telas com menu do produto ficam dentro do `ShellRoute`. Telas cheias, com `Scaffold` próprio, ficam fora dele.
- Caminhos estáticos vêm antes de irmãos com parâmetro (`/imoveis/novo` antes de `/imoveis/:id`).
- Não construa o `GoRouter` com `ref.watch`: use `ChangeNotifier` + `refreshListenable`.

## 3. Módulo de rotas novo (só para produto novo)
- Adicione o valor em `RouteModule` (`route_registry.dart`).
- Registre no bundle que o `main_*.dart` usa: `route_bundle_core.dart` (barber, tracker, grillflow, autoflow, admin) ou `route_bundle_triforce.dart` (alinhamento, bioflow, corretorlink, cerebro, financeiro, imobgrowth).
- Rota não registrada no bundle do flavor não existe naquele app.

## 4. Navegação
- Localize o menu que o produto usa hoje antes de editar: siga o `builder` do `ShellRoute` em `routes_<produto>.dart` e a tela inicial do flavor.
- Os shells baseados em `NavigationTab` (`app_shell.dart`, `admin_shell.dart`, `grillflow_shell.dart`, `guardian_shell.dart`) dependem de `StatefulNavigationShell`. Confirme que o shell está em uso antes de alterá-lo.

## 5. Backend (se a feature precisar)
- Handler novo entra no mapa do produto (`*Queries`/`*Mutations`) em `servidor/src/routes/`. No FitFlow, no arquivo do domínio em `routes/fitflow/`.
- Filtre sempre por organização e use o pool do produto.
- Schema: só mudanças aditivas, aplicadas antes do código que depende delas.
- Crie teste em `servidor/tests/`.

## 6. Validação
- `flutter analyze --no-fatal-infos --no-fatal-warnings` e `flutter test` em `frontend/`. O `flutter-ci.yml` repete os dois no push.
- `npm test` em `servidor/`, se mexeu no backend.
- Abra a tela no flavor certo (`flutter run -t lib/main_<produto>.dart`) e confira a navegação, inclusive voltar e abrir a URL direto na web.
