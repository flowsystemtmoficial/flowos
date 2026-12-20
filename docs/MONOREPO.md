# Organização e operação do monorepo

O FlowOS permanece um monorepo com Flutter, Node, Next.js e .NET. Não foi introduzida uma ferramenta de workspace JavaScript para coordenar tecnologias diferentes. A otimização começa nos limites dos produtos e na publicação reproduzível.

## Produtos e SDKs

`scripts/ci/products.json` centraliza os entrypoints, títulos, logos e projetos Vercel dos seis produtos que já tinham publicação automática. Tokens continuam nos Secrets do GitHub.

AutoFlow, Financeiro e Segundo Cérebro mantêm seus entrypoints, sem provisionar projetos Vercel novos. A landing page Next.js e o desktop .NET mantêm os workflows próprios.

`frontend/.flutter-version` fixa o SDK dos jobs Flutter; `.node-version` fixa o Node dos novos jobs. O SDK e o Node da VPS não são atualizados pelos pipelines.

## Seleção e validação

Push e PR que mudam `frontend/` rodam `flutter-ci.yml` (análise e testes), sem publicar. A web é publicada por `deploy-unified-vercel.yml` (03:00 de Brasília, se `frontend/` mudou nas últimas 25h, ou manual) ou por `deploy-frontend.yml` (manual).

`deploy-frontend.yml` seleciona os produtos a reconstruir. `scripts/ci/affected.mjs` percorre imports, exports, parts e imports condicionais de cada entrypoint.

- Dart alcançável por um produto invalida esse produto.
- Arquivos compartilhados invalidam os produtos dependentes.
- Assets, configurações, arquivos removidos/desconhecidos, histórico indisponível e dependências locais não resolvidas usam a alternativa conservadora: reconstruir todos os produtos potencialmente afetados.
- Execução manual reconstrói os seis produtos.
- O router global ainda agrega vários produtos: muitos arquivos continuam compartilhados. Extrair rotas melhora a manutenção, mas não garante isolamento de compilação ou redução do JavaScript entregue.

Antes dos builds, a análise e os testes Flutter executam uma vez. Erros da análise bloqueiam a publicação; warnings e infos preexistentes permanecem visíveis sem bloquear. Cada build gera artefato e relatório com tamanho em disco e os dez maiores arquivos, não o tráfego comprimido nem o tempo de carregamento.

`flutter-web.yml` é reutilizável, chamado por `deploy-frontend.yml`. A publicação ocorre em `main` após validação, com até três builds simultâneos. Um push novo não cancela uma publicação iniciada.

O filtro de assets permanece habilitado somente no FitFlow, onde já era utilizado. Falhas agora interrompem a build; flavors desconhecidos são rejeitados antes de qualquer alteração. Os demais produtos preservam seus assets até a auditoria das referências usadas em runtime. A restauração roda mesmo se houver falha.

`web-branding.mjs` modifica somente o título e metatags de nome do aplicativo. Capacidade PWA, descrição, viewport e outras metatags são preservadas. Uma logo ausente impede publicar a identidade errada.

## Rotas Flutter

`frontend/lib/core/router/router.dart` mantém autenticação, redirecionamentos e composição. As listas estão em `routes_barber.dart`, `routes_grillflow.dart`, `routes_autoflow.dart`, `routes_alinhamento.dart`, `routes_financeiro.dart`, `routes_cerebro.dart`, `routes_tracker.dart` e `routes_admin.dart`.

As factories preservam caminhos, nomes, builders, redirects e ordem original. `route_pages.dart` centraliza transições; o router reexporta os helpers públicos para manter compatibilidade. Regras de autorização e limites de tenant são preservados.

Imports antigos que escapavam de `lib/` com um `../` excedente foram corrigidos para `package:flow_os/...`, somente onde o arquivo de destino era inequívoco. Os testes das automações verificam que os seis produtos têm grafos locais completos e que uma alteração isolada no entrypoint seleciona apenas seu produto.

Novas rotas pertencem ao módulo correspondente. Extraia bibliotecas compartilhadas quando houver reutilização comprovada; regras de um produto não devem migrar para o núcleo apenas por semelhança visual.

## Backend e rollback

`deploy-server.yml` executa `npm ci`, verificação de sintaxe e `npm test`. O runner descobre testes `tests/*.test.js`, excluindo `*.integration.test.js`, que exigem bancos isolados. A validação não usa bancos de produção.

O workflow empacota os arquivos versionados da revisão validada. A VPS recebe uma cópia em `/root/flowos-deploy-incoming/<run>-<attempt>/`; transferência interrompida não sobrescreve a API ativa. Antes da aplicação, salva `src/`, `package.json` e `package-lock.json` em `/root/flowos-deploy-backups/<run>-<attempt>/`.

`servidor/scripts/setup/deploy_api.sh` aplica o código, instala dependências travadas, reinicia a API e verifica `/health` com tentativas limitadas. Workers de dados/comunicação já existentes no PM2 também reiniciam para carregar o código novo; workers ausentes não são provisionados no deploy da API.

Se instalação, reinício ou saúde falhar, tenta restaurar `src/` e os manifests anteriores, reinstalar dependências e verificar a saúde novamente. O job continua marcado como falha mesmo com rollback bem-sucedido. O rollback cobre a API e suas dependências: não reverte banco, scripts auxiliares, configurações de infraestrutura ou migrações. PM2 mantém o modo existente; não há garantia de zero downtime.

Uploads, downloads e `.env` não são sobrescritos. A publicação da API não altera Nginx, reinicia Traccar nem aplica migrações de comunicação.

As cópias de entrada e backups ficam disponíveis para diagnóstico. Acompanhe o espaço da VPS e defina retenção operacional antes de acumular muitas publicações; não foi adicionada exclusão automática de backups.

## Infraestrutura e migrações

O workflow manual `server-infrastructure.yml`, restrito a `main`, seleciona `communications`, `traccar` ou `nginx`. Usa os arquivos já entregues à VPS e compartilha a trava de concorrência com o deploy da API.

`communications` aplica Compose, migrações e configuração dos workers/backups. Migrações precisam ser compatíveis com o código em execução: aplique alterações aditivas de schema antes de código que dependa delas. Alterações destrutivas exigem procedimento próprio; rollback da API não restaura banco.

Secrets existentes: `VPS_IP`, `VPS_USER`, `VPS_SSH_KEY`, `VERCEL_TOKEN` e, opcionalmente, `TRIFORCE_VERCEL_PROJECT_ID`. Editar esses arquivos localmente não executa um deploy.

## Verificações e ativação

Na raiz: `node --test scripts/ci/tests/*.test.mjs`. No servidor: `npm ci` e `npm test`. No frontend: `flutter pub get --enforce-lockfile`, `flutter analyze --no-fatal-infos --no-fatal-warnings` e `flutter test`.

Após o primeiro PR, confira os jobs e configure `Frontend validation` e `Backend validation` como obrigatórios nas regras da branch, se desejado. Os workflows atendem todos os PRs para não deixar checks obrigatórios pendentes por filtros de caminho; o seletor pula os builds Flutter quando não há mudanças relevantes. Essa configuração remota não é feita por YAML. Revise os artefatos de cada produto antes da primeira publicação consolidada.

README e este documento descrevem o fluxo versionado. Instruções antigas de memória sobre publicação direta na VPS não substituem os workflows atuais.
