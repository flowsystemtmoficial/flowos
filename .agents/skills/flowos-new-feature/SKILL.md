---
name: flowos-new-feature
description: Checklist e fluxo padrão para criar uma nova tela, rota ou feature no ecossistema FlowOS.
---

# Criando Novas Features no FlowOS

Siga este passo-a-passo rigorosamente ao criar uma nova aba ou tela no FlowOS para garantir compatibilidade com a arquitetura do GoRouter e `StatefulShellRoute`.

## 1. Criação do Arquivo da Tela (View)
- Crie o arquivo na pasta apropriada: `lib/features/<nome-da-feature>/presentation/`
- Se a tela for universal, coloque em `lib/core/presentation/` (ou onde for mais lógico).
- Garanta que a tela seja um `StatelessWidget` ou `StatefulWidget` padrão.
- Se for uma tela de aba principal, inclua o `appBar: FlowHeader(title: 'Nome da Tela')`.

## 2. Inserção no Router (`core/router/router.dart`)
1. Localize a declaração do `StatefulShellRoute.indexedStack`.
2. Para cada sistema (BarberFlow ou GrillFlow), as abas são organizadas em instâncias de `StatefulShellBranch`.
3. Adicione uma nova `GoRoute` dentro das `routes` do respectivo `StatefulShellBranch`.
4. Garanta que a ordem das rotas nos branches reflita exatamente a ordem dos ícones na barra de navegação.

## 3. Inserção na Barra de Navegação (`core/router/app_shell.dart`)
1. Vá até o arquivo `app_shell.dart` e localize a classe `FlowNavigationShell`.
2. O componente possui uma lista de `NavigationTab`.
3. Adicione um novo `NavigationTab` correspondente à nova funcionalidade (ícone e rótulo).
4. Verifique se o índice na `NavigationBar` corresponde exatamente ao índice do `StatefulShellBranch` que foi adicionado no `router.dart`.
5. Garanta a sintaxe correta rodando `dart analyze`.

## 4. Teste de Navegação
- Sempre aplique "Hot Reload" após adicionar as rotas e verifique se as abas inferiores (tabs) estão apontando para o conteúdo correto.
