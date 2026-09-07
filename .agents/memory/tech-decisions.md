---
type: reference
created: 2026-08-04
updated: 2026-09-07
---

# Tech Decisions - Transição Arquitetural FlowOS

## 1. Migração de Banco de Dados e Infraestrutura (VPS)
- **Migração do Convex para PostgreSQL + PostGIS**: Banco de dados centralizado em contêiner Docker (`always-restart`) na VPS `167.172.136.42`.
- **Proteção de Memória**: Criação de 2GB de Swap e `swappiness` ajustado para 10 para prevenção de OOM Killer do Postgres.
- **Emulador Convex (`convex_emu.js`)**: Servidor Express em Node.js rodando no PM2 da VPS (porta 4000) servindo respostas baseadas em consultas Postgres, eliminando Convex Cloud.
- **Remoção do Clerk**: Autenticação migrada 100% para Firebase Auth nos aplicativos clientes (BarberFlow/GrillFlow) e para login Convex/JWT próprio no FitFlow.
- **Estrutura da gt_invoices**: Adicionada a coluna `notes text` na tabela `gt_invoices` na VPS, usada para persistir o tipo de plano (`barberflow:premium` ou `barberflow:basic`) durante a geração da fatura Pix.

## 2. Multi-Tenancy e Autorização (Admin vs. Cliente)
- **Cabeçalho `X-App-Flavor`**: 
  - O `ConvexClient` no Flutter envia `X-App-Flavor` (`flowos` para painel Admin, `tracker` para App Cliente, `fitflow` para FitFlow).
  - O emulador da VPS checa o cabeçalho: se for `flowos`, libera acesso completo sem filtros (Admin). Se for `tracker` ou `fitflow`, decodifica o JWT local no header `Authorization` e filtra dados baseando-se na conta vinculada ao e-mail correspondente.

## 3. Gestão de Clientes e Segurança
- **Criação de Clientes com Senha**: 
  - Ao cadastrar cliente no painel Admin, o Flutter inicializa uma instância secundária do Firebase (`Firebase.initializeApp(name: 'Secondary')`) para registrar email e senha no Firebase Auth. O UID gerado é armazenado em `token_identifier` na tabela `gt_clients` do Postgres.
- **Exclusões Seguras (Cascata)**:
  - Exclusão de cliente remove referências nas tabelas vinculadas.
  - Exclusão de rastreador deleta previamente comandos, viagens, histórico e alertas associados para evitar quebras de FK.

## 4. Telemetria e Parser de Comandos (Offline / GPS OFF)
- **Parser de Comandos SMS/GPRS**: Quando o rastreador (ex: Francisco IMEI `867689065672224`) está com `GPS+BD:OFF` e não envia pacotes regulares GPRS, o servidor TCP (`server.js`) intercepta o texto de resposta ao comando `WHERE#`, extrai a latitude/longitude via Regex e força a atualização no Postgres.

## 5. Configurações Dinâmicas por Ecossistema (`ecosystem_configs`)
- **Precedência de assets remotos**: A tabela `ecosystem_configs` no PostgreSQL da VPS contém campos `video_url` e `logo_url` que são carregados pelo `dynamicConfigService` ao inicializar o app. Esses valores têm **prioridade absoluta** sobre os assets locais do Flutter declarados em `pubspec.yaml`.
- **Regra**: Ao trocar o vídeo ou logo de um flavor, sempre verifique e atualize (ou limpe) o campo correspondente em `ecosystem_configs` via `docker exec flowos-postgres psql ...`. Sem isso, a troca do arquivo local não terá efeito no app.
- **Chaves**: `video_url` → controla o vídeo de login. `logo_url` → controla a logo exibida na tela de login e cabeçalhos.

## 6. Splash de Vídeo (`SplashVideoScreen`) — Padrão Multi-Flavor
- **Controle de "já exibido"**: O splash de vídeo usa `SharedPreferences` com uma chave por flavor (`tracker_splash_video_shown`, `barber_splash_video_shown`) para exibir apenas na primeira abertura.
- **Condição no `app.dart`**: O bloco que controla o splash verifica `(config.flavor == Flavor.tracker || config.flavor == Flavor.barber) && !kIsWeb`.
- **Regra**: Para adicionar splash de vídeo a um novo flavor, adicione a chave de prefs correspondente em `_initApp()` and `_onSplashVideoFinished()`, e inclua o flavor na condição do `build()`.
- **Web**: O splash de vídeo **nunca** roda na web (`!kIsWeb` é obrigatório). Apenas mobile (Android/iOS).

## 7. Sincronização e Conectividade de Rastreadores (Traccar & J16)
- **Sincronização de Mutations no Backend**: As mutations `gt_trackers:create` e `gt_trackers:update` no emulador Convex da VPS invocam `registerImeiInTraccar` em background para registrar os novos IMEIs na base do Traccar imediatamente, prevenindo rejeição do hardware por `WARN: Unknown device`.
- **IP Direto nas Configurações SMS**: Devido a problemas de resolução DNS de domínios raiz na infraestrutura atual (como `fgaos.com.br` sem apontamento `A`), o comando SMS de servidor (`SERVER`) deve ser configurado com o IP direto da VPS (`167.172.136.42`) em vez do domínio, assegurando conexão imediata e evitando timeouts de DNS do chip GSM.
- **Ciclo de Vida do Rastreador**: Adicionada a coluna `lifecycle_status` no banco de dados (`gt_trackers`) para marcar os equipamentos como `estoque`, `configurado` ou `instalado`, o que permite organizar rastreadores que ainda não foram instalados ou que foram temporariamente desligados.

## 8. Prioridade de Roteamento (GoRouter)
- **Casamento de Rotas no router.dart**: Para evitar que rotas parametrizadas (ex: `/:userId`) interceptem e capturem requisições de sub-rotas estáticas (ex: `/new`), rotas estáticas e mais específicas devem sempre ser definidas acima e com maior precedência.

## 9. Integração do FitFlow (PWA & VPS)
- **Remoção do Clerk e SSO**: A dependência do Clerk foi totalmente removida do frontend do FitFlow. A autenticação foi unificada por login direto via Convex, conectando-se diretamente à VPS.
- **Banco de Dados do FitFlow**: Criamos um pool separado em `db_fitflow.js` apontando para o banco `db_fitflow` na VPS. Foram estruturadas 14 tabelas (incluindo turmas, faturas, loja, sponsors e membros) via Prisma.
- **Roteamento de API Emulada**: Criado o submódulo `fitflow_routes.js` que emula as queries, mutations e actions essenciais do Convex no Express, permitindo o funcionamento completo das features do FitFlow.
- **Configuração de Execução do Prisma na VPS**: Para evitar timeouts de download e falta de memória na VPS, os comandos Prisma (ex: `npx prisma db push`) devem ser executados obrigatoriamente dentro do diretório `/root/servidor_tcp/prisma` (onde a instalação local do Prisma está presente).

## 10. Execução de Migrações e Scripts de Banco de Dados Localmente
- **Túnel SSH Obrigatório**: Para conectar scripts locais ao PostgreSQL da VPS, certifique-se de que o túnel SSH local está ativo na porta 5432: `ssh -o StrictHostKeyChecking=no -N -L 5432:localhost:5432 root@167.172.136.42`.
- **Resolução do Caminho do `.env`**: Em scripts contidos em `servidor/scripts/migrations/`, sempre carregue o arquivo de ambiente subindo dois níveis com `path.join(__dirname, '../../.env')` em vez de um único nível para evitar carregamento nulo.
- **Sanitização de Aspas da URL**: Como strings de conexão do `.env` podem conter aspas literais, limpe-as antes de instanciar o `Pool` para evitar o erro `SCRAM-SERVER-FIRST-MESSAGE: client password must be a string`:
  ```javascript
  let connectionString = process.env.GUARDIAN_DATABASE_URL;
  if (connectionString && connectionString.startsWith('"') && connectionString.endsWith('"')) {
    connectionString = connectionString.slice(1, -1);
  }
  ```

## 11. Validação de formato de e-mail (não 2FA)
- **Frontend**: `frontend/lib/core/utils/email_validator.dart` — `isValidEmail`, `validateEmail`, `validateLoginIdentifier` (username OU e-mail: só valida formato se houver `@`).
- **Backend**: `servidor/src/lib/email_validator.js` — usado em `/auth/register`, update user, check-email, forgot/reset password, `api:createMember`/`updateMember` (Agenda OS) e `students:updateMyEmail` (FitFlow).
- Rejeita strings como `a@b` ou sem domínio com TLD; não envia código OTP só por digitação inválida.

## 12. Lembretes de mensalidade Sentinela GPS
- Job diário em `sentinela_billing_notifications.js`: 10/5/3/1 dia antes + overdue todo dia (inclui vence hoje).
- Canais: e-mail Resend + `gt_client_notifications` (inbox) + FCM tópicos `vehicle_*`.
- Dedupe em `gt_billing_reminder_log`. Frontend mistura com `gt_alerts` em `notifications_provider.dart`.


