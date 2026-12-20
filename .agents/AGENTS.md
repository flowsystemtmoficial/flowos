# Diretrizes Técnicas do Workspace — FlowOS (Flutter & PWA)

> Este arquivo documenta as regras técnicas **obrigatórias** de desenvolvimento do ecossistema FlowOS (SentinelaGPS, BarberFlow/Agenda OS, GrillFlow, FGA Group Admin), cobrindo Flutter Web/Mobile, o backend Convex-emulado e a integração com a VPS.
>
> **Como usar:** antes de qualquer alteração, leia a seção "0. Antes de Começar". Cada seção é independente — vá direto ao tópico relevante pelo índice abaixo.

---

## 📑 Índice

0. [Antes de Começar](#0-antes-de-começar)
1. [Build, Flavors e Compilação Web](#1-build-flavors-e-compilação-web)
2. [Prevenção de Out Of Memory (OOM) no Flutter Web](#2-prevenção-de-out-of-memory-oom-no-flutter-web)
3. [Safe Areas e Barras de Status do PWA](#3-safe-areas-e-barras-de-status-do-pwa)
4. [Componentização Visual, Responsividade e Localização de Negócio](#4-componentização-visual-responsividade-e-localização-de-negócio)
5. [Kanban, Drag & Drop e Navegação em Headers](#5-kanban-drag--drop-e-navegação-em-headers)
6. [Git — Higiene do Repositório em Scripts de Build](#6-git--higiene-do-repositório-em-scripts-de-build)
7. [Calendário, Cache e Layouts Resilientes](#7-calendário-cache-e-layouts-resilientes)
8. [Deploy: VPS (Backend) vs. Local (Frontend PWA)](#8-deploy-vps-backend-vs-local-frontend-pwa)
9. [Backend ↔ Frontend: Pools, Schema e Rotas](#9-backend--frontend-pools-schema-e-rotas)
10. [Robustez Visual e Manipulação de Mídia](#10-robustez-visual-e-manipulação-de-mídia)
11. [Higiene de Código e Arquitetura Modular do Servidor](#11-higiene-de-código-e-arquitetura-modular-do-servidor)
12. [Redirecionamento HTTP → HTTPS no Dart](#12-redirecionamento-http--https-no-dart)
13. [ADB, Ciclo de Vida do App e Application IDs](#13-adb-ciclo-de-vida-do-app-e-application-ids)
14. [SharedPreferences e Estado de Autenticação](#14-sharedpreferences-e-estado-de-autenticação)
15. [Versionamento de Builds (Play Store / App Store)](#15-versionamento-de-builds-play-store--app-store)
16. [Execução de SQL na VPS](#16-execução-de-sql-na-vps)
17. [Troca de Logo de Flavor e Ícones Nativos](#17-troca-de-logo-de-flavor-e-ícones-nativos)
18. [Rastreadores: Traccar & Protocolo GT06/J16](#18-rastreadores-traccar--protocolo-gt06j16)
19. [Uploads de Mídia: Limites no Nginx/Express](#19-uploads-de-mídia-limites-no-nginxexpress)
20. [Regras Específicas do Sentinela GPS](#20-regras-específicas-do-sentinela-gps)
21. [Resiliência Local, Web (Next.js) e Tipagem Estrita](#21-resiliência-local-web-nextjs-e-tipagem-estrita)
22. [Invariantes de Layout Flutter, Share e Command Center](#22-invariantes-de-layout-flutter-share-e-command-center)
23. [Push Notifications (FCM Topics)](#23-push-notifications-fcm-topics)
24. [Gerenciamento de Vídeos e Assets de Abertura (Splash/Login)](#24-gerenciamento-de-vídeos-e-assets-de-abertura-splashlogin)
25. [Diretrizes Específicas do FitFlow](#25-diretrizes-específicas-do-fitflow)
26. [Configuração de Novos Flavors no Android (Google Services & AAPT)](#26-configuração-de-novos-flavors-no-android-google-services--aapt)
27. [Preservação de Scripts de Diagnóstico e Consultas Auxiliares](#27-preservação-de-scripts-de-diagnóstico-e-consultas-auxiliares)
28. [Estrutura de Pastas do Monorepo e do Servidor](#28-estrutura-de-pastas-do-monorepo-e-do-servidor)
29. [Gestão de Assets e Otimização de Tamanho de Builds (APKs/Web)](#29-gestão-de-assets-e-otimização-de-tamanho-de-builds-apksweb)
30. [Diagnóstico e Otimização do Ambiente de Desenvolvimento Local (Linux)](#30-diagnóstico-e-otimização-do-ambiente-de-desenvolvimento-local-linux)
31. [Diretrizes Específicas do AutoFlow](#31-diretrizes-específicas-do-autoflow)

---

## 0. Antes de Começar

* **Confirmação de escopo obrigatória**: antes de propor qualquer alteração ou comando, leia `.agents/memory/MEMORY.md` para identificar se a tarefa pertence ao **backend/VPS** ou ao **frontend local**. As regras de deploy são diferentes para cada um (ver [Seção 8](#8-deploy-vps-backend-vs-local-frontend-pwa)).
* **Atualização de memória**: toda nova regra técnica, correção de bug crítico ou decisão de infraestrutura deve ser integrada a `.agents/memory/` para evitar regressões em chats futuros.
* **Higiene em Comentários**: Ao desativar ou comentar blocos de layout e navegação legados (`/* ... */`), garanta que as chaves de fechamento (`}`) das classes ativas sejam declaradas e fechadas síncronas antes do bloco de comentário para evitar erros de compilação léxica (`Can't find '}'`).
* **Estabilidade Vertical (Sem Overflows)**: Ao migrar e simplificar barras de navegação globais, centralize atalhos dinâmicos em modais acionados pelo header (`onPlusTap`). Evite componentes de carrossel de altura rígida em telas de fluxos densos, prevenindo overflows de RenderFlex de poucos pixels na base de telas menores.

---

## 1. Build, Flavors e Compilação Web

* **Flag `--web-renderer` removida**: o SDK Flutter instalado (3.22/3.24+) **não aceita mais** `--web-renderer html/canvaskit`. Nunca use essa flag em builds ou scripts. Deixe o Flutter escolher o renderizador automaticamente, ou use `--wasm` quando aplicável.
* **Entrypoint por flavor**: o arquivo padrão `lib/main.dart` **não é usado** neste ecossistema. Sempre especifique o entrypoint do flavor:
  ```bash
  flutter build web -t lib/main_barber.dart
  ```

---

## 2. Prevenção de Out Of Memory (OOM) no Flutter Web

* **Contexto**: `PictureRecorder`/`Canvas` usados para marcadores de mapa alocam memória gráfica nativa (`ui.Image`, `ui.Picture`) na GPU do navegador. Sem descarte, isso causa vazamento severo de RAM e crash/reinício do PWA no celular.
* **Regra**: sempre chame `.dispose()` em toda instância temporária de `ui.Image` e `ui.Picture` logo após extrair os bytes com `toByteData()`.

  ```dart
  final picture = recorder.endRecording();
  final img = await picture.toImage(width, height);
  final data = await img.toByteData(format: ImageByteFormat.png);

  // Liberação síncrona obrigatória de memória na GPU do navegador
  picture.dispose();
  img.dispose();
  ```

* **Estabilização do Zoom/Gestos no Google Maps (Web/PWA):**
  * **Problema:** Redesenhar marcadores via `setState` ou reconstruir o widget `GoogleMap` enquanto o usuário faz gestos de pinch-zoom ou arraste na Web causa concorrência de ponteiros de toque no DOM e travamento/reinício do PWA (GPU OOM).
  * **Regra:** Durante movimentos da câmera (pinch-zoom/arraste), congele as atualizações de marcadores.
    1. No `onCameraMoveStarted`, se for Web (`kIsWeb`), salve os marcadores atuais em um conjunto temporário (ex: `_frozenMarkers = _markers.values.toSet()`) e ative uma flag `_isCameraMoving = true`.
    2. No `GoogleMap` widget, use `markers: (kIsWeb && _isCameraMoving) ? _frozenMarkers : _markers.values.toSet()`.
    3. No callback dos animadores ou streams, se `_isCameraMoving && kIsWeb`, atualize o marcador apenas em memória e marque `_pendingMarkerUpdate = true`, evitando chamar `setState`.
    4. No `onCameraIdle`, defina `_isCameraMoving = false`, limpe `_frozenMarkers` e dispare `setState()` se houver `_pendingMarkerUpdate`.

* **Resiliência de Streams em Conexões Móveis (3G/4G/5G)**:
  - **Problema**: Disparar `controller.addError(e)` no loop de polling de conexões em tempo real (`watchQuery`) quando ocorre uma falha temporária de internet faz com que a Stream do Dart seja cancelada e encerrada automaticamente, travando a UI do mapa de rastreamento até que o app seja reaberto.
  - **Regra**: Em streams contínuas de tempo real, capture falhas de conexão/SocketException no bloco `try-catch`, logue o erro em console para fins de diagnóstico, mas **não emita o erro no controller** (`addError`). O timer de polling continuará tentando síncrono e, assim que o sinal de internet do celular retornar, as atualizações do mapa e da ignição se restabelecerão de forma transparente.

---

## 3. Safe Areas e Barras de Status do PWA

* **Problema**: com status bars transparentes (`black-translucent` no iOS), o navegador pode expor o fundo branco padrão da página na Safe Area do topo se `html`/`body` não tiverem cor definida.
* **Regra**: garanta em `web/index.html` uma regra CSS explícita para `html` e `body` com a cor escura do tema (ex.: `background-color: #0B0C10 !important`), evitando flashes brancos na inicialização e nas margens do app.

---

## 4. Componentização Visual, Responsividade e Localização de Negócio

* **`GlassContainer`**: sempre prefira o widget customizado `GlassContainer` a implementar manualmente `ClipRRect` + `BackdropFilter` + `ImageFilter.blur`. Configure cores de fundo distintas para web (`mobileWebBgColor`, **sólida e opaca**, sem alpha) e nativo (`nativeBgColor`, com a opacidade do tema) — isso evita travamentos/queda de FPS ao renderizar blur na web móvel.
  - **Contraste em Mapas de Satélite/Híbridos**: Elementos informativos flutuantes de status (ex: banner de modo descanso/sleeping) nunca devem usar fundos transparentes de baixa opacidade (como alpha 0.15) pois ficam ilegíveis sobre o mapa de satélite. Use cores escuras de alta densidade como fundo (`Color(0xFF0F1115)` com opacidade mínima de `95%` ou `0.95`) combinadas com bordas coloridas no tom do status para garantir contraste e leitura imediata.
  - **Profundidade no Stack**: Banners informativos que flutuam sobre painéis de detalhes inferiores devem ser declarados **depois** dos painéis no `Stack` do Scaffold para serem desenhados por cima deles em caso de sobreposição.
  - **Evitar Sobreposição Física**: Calcule a propriedade `bottom` do banner flutuante de forma reativa ao estado de minimização do painel (ex: `bottom: showCard ? (_isMinimized ? 210 : 440) : 32`) garantindo que ele suba e fique sempre visível acima do card maximizado.
* **Overflow horizontal em badges/rótulos**: para `Row` com `mainAxisSize: MainAxisSize.min` contendo texto dinâmico (ex.: badges de plano em headers), envolva em `LayoutBuilder` e limite o texto com `ConstrainedBox` a `(constraints.maxWidth - delta).clamp(0.0, double.infinity)`, com `TextOverflow.ellipsis`.
* **Marcadores de mapa (tamanho e animação)**:
  * Largura lógica condicional: `(kIsWeb ? 40.0 : 64.0) * pixelRatio`.
  * Para marcadores de veículos/moto, reduza o tamanho para cerca de `48.0 * pixelRatio` e utilize `FilterQuality.high` no `Paint` do Canvas para garantir a nitidez do ícone reduzido.
  * Evite animadores de transição de marcadores (`_animators[id]?.animateTo(...)`) na Web — use reposicionamento direto.
  * Evite banners dinâmicos ou strings complexas recalculadas sobre marcadores (ex.: duração de parada) na Web — restrinja ao nativo com `!kIsWeb`.
  * **Cache e Pre-carregamento**:
    * Salve os ícones gerados em um mapa estático (`static final Map<String, BitmapDescriptor>`) no estado do widget para que persistam em memória durante a sessão, evitando flashes visuais e downloads repetidos ao abrir/fechar o mapa.
    * Pré-carregue a imagem padrão do veículo (`assets/MOTOS/broz2016.png`) em `initState` para torná-la disponível imediatamente na primeira build.
    * Utilize a própria imagem padrão pré-carregada como fallback enquanto a imagem customizada (de rede) de um veículo carrega, eliminando por completo a exibição temporária de pontos neon (como o ponto laranja e vermelho).
  * **Cache de Disco e Web-Safe**:
    * Para imagens de rede, utilize cache local em disco no mobile (via `path_provider` + `HttpClient`) e use requisições diretas web-safe (via `package:http/http.dart`) na web para aproveitar o cache automático do navegador.
  * **Reatividade com Riverpod no Widget**:
    * `WidgetRef.listen` (chamado dentro do método `build`) **não** suporta a propriedade `fireImmediately: true` (restrita ao `ProviderRef`). Se precisar processar dados já carregados no primeiro build, verifique o estado e agende uma chamada pós-frame de forma segura usando `WidgetsBinding.instance.addPostFrameCallback`.
* **Telas compartilhadas entre flavors** (ex.: Suporte/FAQ): alterne dados textuais e paleta Neon dinamicamente pelo flavor ativo (`appConfigProvider`) — ciano `Color(0xFF00E5FF)` para `Flavor.tracker`/Sentinela GPS, roxo `Color(0xFF8B5CF6)` para `Flavor.barber`/BarberFlow.
* **Termos de negócio (beleza/tatuagem)**: use sempre `businessLocalizationProvider` para rótulos dinâmicos (`loc.barberText`, `loc.barbersText`, `loc.newBarberText`, `loc.registerBarberText`, `loc.haircutCompleted`). Nunca fixe strings estáticas de termos de negócio em listagens, cadastro, agendamento ou menus.
  * Em callbacks/métodos fora do `build` (ex.: `_createBarber`, `_buildCalendarBody`), leia a localização com `ref.read(businessLocalizationProvider)` para evitar erros de escopo.
* **Empty states**: em telas vazias por falta de profissionais (ex.: agenda), use mensagem contextualizada via provider de localização + botão de atalho (ex.: para `/barbers/new` com label `loc.newBarberText`).
* **`FlowBackground`**: qualquer tela dentro de `FlowBackground` (ex.: ShellRoute do FGAOS) deve ter `Scaffold(backgroundColor: Colors.transparent)`, senão o Scaffold cobre o gradiente animado de fundo.
* **Cards com glassmorphism**: use fundo escuro translúcido (ex.: `const Color(0xFF0e0f14).withOpacity(0.4)`) em vez de cinza claro/sólido, para que a UI já apareça escura enquanto imagens assíncronas carregam.
* **Avatares padrão**: nunca use URLs externas genéricas (ex.: Unsplash) para avatar/loader padrão. Sem foto de perfil, renderize avatar local com iniciais do nome, estilizado na cor neon do flavor ativo — evita travamento por latência/firewall corporativo.
* **Inicialização de Formulários com Riverpod**: Para formulários de edição de dados (como Perfil), nunca use `ref.listen` direto no método `build` para popular controllers de texto. Isso gera race conditions que apagam o input em andamento do usuário a cada rebuild. Inicialize os controllers uma única vez no `didChangeDependencies` utilizando `WidgetsBinding.instance.addPostFrameCallback`.

---

## 5. Kanban, Drag & Drop e Navegação em Headers

* **Altura das colunas Kanban (Web/Desktop)**: para colunas com `Expanded(child: ListView.builder(...))` rolando de forma independente com cabeçalho fixo, a `Row` que agrupa as colunas **deve** usar `crossAxisAlignment: CrossAxisAlignment.stretch` — evita `Viewport has unbounded height`.
* **Draggable vs. LongPressDraggable**: em Desktop/Web, prefira `Draggable` direto (mais ágil ao mouse). Use `LongPressDraggable` só em mobile, para não conflitar com o scroll vertical (delay recomendado: `150ms`).
* **Feedback do Draggable**: o widget de `feedback` é renderizado fora da árvore do `MaterialApp` e pode perder estilização (ex.: underline duplo amarelo). Envolva sempre em `Material(color: Colors.transparent, child: cardWidget)`.
* **Botão de voltar em telas secundárias**: configure `FlowHeader` com `automaticallyImplyLeading: true` e `leading: IconButton(onPressed: () => context.pop())`. Lembre-se do import `package:go_router/go_router.dart`.
* **Polylines no Google Maps**: nunca declare `strokeCap` em `Polyline`. Use `startCap: Cap.roundCap`, `endCap: Cap.roundCap` e `jointType: JointType.round` para cantos arredondados sem falha de compilação.

---

## 6. Git — Higiene do Repositório em Scripts de Build

* **Restauração de arquivos temporários**: builds web que editam `web/index.html`/`web/manifest.json` (título, logo) devem rodar `git checkout` desses arquivos logo após a build — **independente de sucesso ou erro** — mantendo o repositório limpo.
* **Múltiplos entrypoints**: com vários flavors (GrillFlow, Agenda OS, Sentinela GPS...), a build dinâmica deve mapear o entrypoint alvo (`main_grillflow.dart`, `main_barber.dart` etc.), ajustar `<title>`, `manifest.json` e ícones (`favicon.png`, `Icon-192.png`) e restaurá-los logo depois.
* **Associação de flavor em artefatos exportados**: scripts de cópia/renomeação de APK/AAB devem filtrar pelo nome do flavor (`app-${flavor}-release.apk`). Nunca use buscas genéricas (`*.apk`, `app-release.apk`) quando múltiplos apps compartilham o diretório de build — risco de copiar artefato obsoleto de outro produto.
* **Deploy Vercel sem hack de `.git`**: o antigo CLI bash (`run.sh`, removido) renomeava `.git` para `.git_temp` durante o link do projeto na Vercel para evitar associação automática indesejada. O dashboard nativo (`central/`) não precisa desse workaround — ele escreve `.vercel/project.json` diretamente (`VercelActions.WriteVercelProjectJson`), sem tocar na pasta `.git`.

---

## 7. Calendário, Cache e Layouts Resilientes

* **Normalização de datas**: o banco mistura `YYYY-MM-DD` e ISO estendido (`YYYY-MM-DDTHH:MM:SS.mmm`). Normalize sempre no frontend (substring de 10 chars ou comparação estrita ano/mês/dia via `_isSameDay`) para evitar falhas de filtragem por fuso horário.
* **Pré-seleção do usuário logado**: em dropdowns/filtros por membro (ex.: Visão Diária), cruze `currentUserProvider.email` com a lista de membros e pré-selecione a agenda do usuário logado — evita telas vazias/confusas na inicialização.
* **Cache em `initState`**: em telas críticas (agendamentos, transações), invalide o provider com `ref.invalidate()` dentro de `WidgetsBinding.instance.addPostFrameCallback` no `initState`, forçando sincronização com a VPS.
* **Rodapés de modais/diálogos**: use `Wrap(alignment: WrapAlignment.end, spacing: ...)` em vez de `Row` fixo, para evitar `RenderFlex overflowed` em telas estreitas.
* **Serviços compostos (combos)**: agendamentos podem ter múltiplos serviços separados por `" + "` (ex.: `"Cabelo + Barba"`). O parser deve separar, somar durações, acumular preços e usar a primeira imagem de serviço válida.
* **Cards de timeline com altura variável**: use `ListView(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), padding: EdgeInsets.zero)` em vez de `Column`, evitando `RenderFlex` fatal quando as fontes do sistema são ampliadas. Mantenha sincronizada a altura de compactação com o padding vertical.
* **Visão mensal (PWA/Mobile)**: evite Gantt horizontal ou tabelas com rolagem multi-eixo. Prefira grid tradicional (7 colunas, domingo–sábado) com dots de densidade neon e, ao clicar, um `Bottom Sheet` com a lista cronológica de atendimentos.

* **Fechamento Retroativo de Viagens (Gaps de Sleep)**:
  - **Contexto**: Quando o veículo desliga a ignição e entra em modo sleep/descanso, o rastreador corta a telemetria física, impedindo o acionamento de temporizadores do servidor.
  - **Regra**: Ao receber um novo ping de telemetria, o backend deve validar no histórico se o gap de inatividade offline do veículo foi maior que **10 minutos**. Em caso afirmativo, a viagem ativa antiga deve ser encerrada retroativamente no timestamp exato do último ping recebido no histórico antes de iniciar a nova viagem, evitando o agrupamento indevido de rotas longas.

* **Restauração de Preferências no Hot Restart**:
  - **Problema**: Durante o Hot Restart do Flutter, os providers de estado do Riverpod (como `currentUserProvider`) começam nulos enquanto a sessão é restaurada assincronamente a partir do disco, gerando chaves vazias de preferências de veículos no mapa.
  - **Regra**: Widgets que realizam consultas por e-mail ou chaves de preferência no primeiro frame da montagem devem ler a chave `'auth_user_email'` diretamente do `SharedPreferences` síncrona/assincronamente como fallback imediato para garantir que o veículo correto seja selecionado de primeira.

---

## 8. Deploy: VPS (Backend) vs. Local (Frontend PWA)

* **Backend e migrações SQL**: deploy 100% automatizado via GitHub Actions ao commitar/push na branch `main`. **Nunca** use SSH manual nem `rsync` para aplicar arquivos ou migrar o banco: edite localmente. Exceção para código do `servidor/`: publicar pelo MCP `fgaos-vps`, com o procedimento da seção "Deploy" do `CLAUDE.md` (checagem de hash, backup, `/health` e push em seguida). Banco e migrações seguem exigindo pedido explícito.
* **Deploy Alternativo via API HTTPS do MCP (Rede Corporativa / Sem SSH)**:
  - **Contexto**: Se o desenvolvedor estiver em uma rede corporativa que bloqueia a porta 22 (SSH/rsync), o deploy convencional falhará.
  - **Solução**: Utilize a API HTTPS do MCP na VPS (`https://api.fgaos.com.br/mcp/exec`) na porta 443. Faça requisições POST autenticadas usando o token exposto pelo processo local `mcp-bridge.js`.
  - **Contornando Limites de Payload (HTTP 413)**: O Express na VPS limita o tamanho de JSON (geralmente a 100kb). Para arquivos grandes (como `convex_emu.js`):
    1. Compacte o arquivo local com `gzip` e converta-o para `Base64` (reduzindo o tamanho em ~75%).
    2. Escreva o conteúdo temporário na VPS via `vps_write_file` como `.gz.b64` (ex: `/root/servidor_tcp/src/convex_emu.js.gz.b64`).
    3. Restaure o arquivo original na VPS via `vps_run_command` com:
       `base64 -d /root/servidor_tcp/src/convex_emu.js.gz.b64 > /root/servidor_tcp/src/convex_emu.js.gz && gunzip -f /root/servidor_tcp/src/convex_emu.js.gz && rm -f /root/servidor_tcp/src/convex_emu.js.gz.b64`
    4. Reinicie o serviço remoto via `vps_run_command` rodando `pm2 restart server`. *(Nota: O Nginx retornará um erro 502 momentâneo durante o restart do próprio processo Node da API MCP, o que é esperado).*
* **Frontend (PWA/Flutter)**: edite localmente, compile com `flutter build web` (sem `--web-renderer`, ver [Seção 1](#1-build-flavors-e-compilação-web)) e faça deploy da pasta `/build/web` correspondente.
* **Automação de Deploy na Vercel via GitHub Actions (CI/CD)**:
  - **Ignorar bloqueios de rede local (Porta 22/SSH)**: Para desenvolvedores sob redes corporativas restritas, utilize a automação do GitHub Actions. Os runners do GitHub Actions executam na nuvem e publicam o deploy sem restrições de firewall local.
  - **Segredo do Repositório**: Certifique-se de que a credencial `VERCEL_TOKEN` (Personal Access Token da Vercel) está cadastrada nos *Secrets* do GitHub.
  - **Mapeamento de IDs da Vercel**: Os arquivos de configuração de deploy automático (`.github/workflows/deploy-<flavor>-vercel.yml`) devem injetar no diretório `build/web/.vercel/project.json` os IDs corretos de cada flavor:
    - **Sentinela GPS (sentinelagps)**: `projectId: prj_lLl9AWWBlIgw6Jvtt0wQHS22Mlcw`, `orgId: team_SZO3A6xJmtO9q2QCTS1KNODa`
    - **Agenda OS (barberflow)**: `projectId: prj_bZVWudIfyAUSvKiUcZa6sjMjS39e`, `orgId: team_SZO3A6xJmtO9q2QCTS1KNODa`
    - **FGA OS Admin (fgaos)**: `projectId: prj_oT8kX32jRoTnNtsApAvMa1M0SFmi`, `orgId: team_SZO3A6xJmtO9q2QCTS1KNODa`
    - **GrillFlow (gestaochef)**: `projectId: prj_7sPCDLZIhAgWcssIyrE5hWLRGGJY`, `orgId: team_SZO3A6xJmtO9q2QCTS1KNODa`
    - **FitFlow (fitflow)**: `projectId: prj_2x82NYXQ31mrbPjfkvp1PIrABLBM`, `orgId: team_SZO3A6xJmtO9q2QCTS1KNODa`
    - **Triforce (triforce)**: `projectId: prj_mi2KJgfiAcuhmnWMVcqQAM9lb8vg`, `orgId: team_SZO3A6xJmtO9q2QCTS1KNODa`
  - **Robustez na Cópia de Logos**: Para evitar falhas de build na nuvem decorrentes de arquivos de marca ausentes ou renomeados:
    - Use verificações condicionais (ex: `if [ -f <caminho> ]`) antes de copiar arquivos de marca opcionais (como o logo do GrillFlow).
    - Garanta o mapeamento correto de arquivos com nomes específicos (como `Logo_slogan(branco).png` do FGA OS).

---

## 9. Backend ↔ Frontend: Pools, Schema e Rotas

* **Pools de banco (PostgreSQL)**: use `barberPool` exclusivamente para tabelas do ecossistema BarberFlow (`organizations`, `members`, `services`, `categories`, `users` locais). Use `pool` apenas para o banco global (`auth_users`, `gt_clients`). A tabela `organizations` **não existe** no pool global.
* **Extração de Token de Autenticação no Emulador**: O helper `getUserEmailFromRequest(req)` deve ler o token JWT tanto do cabeçalho `Authorization: Bearer <token>` quanto do corpo da requisição (`req.body.args.token` ou `req.body.token`). Isso evita erros de "Não autorizado" em Actions ou chamadas em estados de transição de token.
* **Fallback de Administrador Global no Fitflow**: A função `getFitflowUser(req)` deve conter um fallback especial para `admin@flowos.com`. Caso o usuário logado seja o master admin e não possua uma vinculação de academia no banco, a API deve associar a primeira organização (`organizations`) cadastrada, garantindo a autorização de ações como cadastro de planos.
* **snake_case → camelCase**: ao retornar registros do backend (ex.: `barber_routes.js`), converta campos snake_case para camelCase (`photo_url` → `photoUrl`) para casar com os modelos Flutter.
* **Rotas aninhadas**: confira sempre `lib/core/router/router.dart` antes de criar links. Rotas dentro de `routes: [...]` de uma rota pai são absolutas por concatenação (ex.: `services` dentro de `/members` → `/members/services`).
* **Roteamento de Configurações/Perfil por flavor**: Garanta o mapeamento correto e exclusivo de rotas de configurações/perfil de administrador em `FlowCommandCenterHeader` para evitar erros de `Página não encontrada`:
  * `Flavor.fitflow` → `/admin/perfil`
  * `Flavor.flowos` → `/admin/settings`
  * `Flavor.grillflow` → `/grillflow/configuracoes`
  * Demais flavors (como `Flavor.barber` e `Flavor.tracker`) → `/settings`.
* **Upload e Persistência de Imagens de Perfil**: No processo de upload de avatares (alunos/admins), o frontend gera um `storageId` temporário via `auth:generateUploadUrl`. O backend deve:
  * Nas mutations (`createStudent`, `updateStudent`, `updateMyProfile`), receber o `imageStorageId` e, caso fornecido, converter para a URL absoluta da foto (ex: `${baseUrl}/uploads/${imageStorageId}`) e persistir na coluna `photo_url` correspondente no Postgres.
  * Nas queries (`getMe`, `getStudentById`, listagens de alunos), fazer o mapeamento reverso convertendo a coluna `photo_url` do Postgres para a propriedade `avatarUrl` esperada pelo frontend.
* **Tratamento de Data de Nascimento no Prontuário**: No frontend, o prontuário do aluno (`member_detail_page.dart`) faz cast de `birthDate` como string e utiliza o método `.split('-')` esperando o formato `YYYY-MM-DD`. O backend deve formatar explicitamente qualquer campo de data de nascimento para string antes de retornar no JSON do Convex-emulado, evitando crashes de tipo/conversão no Flutter Web.
* **Fallback de nome de perfil (backend)**: em `api:getUserContext`, se a query em `users` local retornar nulo ou nome igual ao e-mail, consulte `auth_users` (global) e use `username` como fallback antes do e-mail completo.
* **Colisão de chaves do Navigator ao fechar diálogos**: ao navegar a partir de um item dentro de dialog/bottom sheet logo após fechá-lo, capture o `GoRouter` **antes** do pop e navegue dentro de `Future.microtask()`, evitando `!keyReservation.contains(key)`:

  ```dart
  onTap: () {
    final router = GoRouter.of(context);
    router.pop();
    Future.microtask(() {
      router.push('/target-route');
    });
  }
  ```
* **Alias de rotas**: use constantes globais em `router.dart` em vez de strings hardcoded, propagando mudanças de path automaticamente.
* **Prioridade de casamento no GoRouter**: caminhos estáticos/específicos (ex.: `/admin/products/:id/users/new`) devem ser declarados **antes** de caminhos com parâmetro dinâmico na mesma posição (ex.: `/admin/products/:id/users/:userId`) — senão `"new"` é interpretado como `:userId`.
* **Reatividade do GoRouter com Riverpod**: nunca recrie o `GoRouter` com `ref.watch` direto de providers de estado no `routerProvider` (trava a UI / exige Hot Restart). Use um `ChangeNotifier` auxiliar (ex.: `RouterTransitionNotifier`) escutando `authStateProvider`/`currentUserProvider`, disparando `notifyListeners()` e conectado via `refreshListenable`; a função `redirect` deve ler o estado com `ref.read`.
* **Logout local resiliente**: a limpeza da sessão local (`SharedPreferences`, estado local) nunca deve ser bloqueada por falha de rede. Envolva a chamada remota (`/auth/logout`) em `try-catch` isolado e garanta `_clearLocalSession()` em `finally` — evita que um 401 impeça o logout local.
* **Invalidação de cache de contexto de usuário**: `FutureProvider`s de perfil/contexto (ex.: `userContextProvider`) devem dar `watch` em um provider de estado do usuário (ex.: `currentUserProvider`), garantindo descarte imediato do cache no logoff e recálculo com o novo token no próximo login — evita vazamento de dados entre usuários (ou fallback indevido para admin no emulador Convex).
* **Enum de `command_type` (`gt_commands`)**: o Postgres restringe `command_type` a `block_engine`, `unblock_engine`, `request_location`, `reset_device`, `set_interval`, `get_info`, `custom`. Novos tipos semânticos no Flutter (ex.: `interval_eco`, `sleep_on`, `sleep_off`, `static_interval`) **devem** ser mapeados para `set_interval` ou `custom` antes de `gt_commands:send`, senão o Postgres rejeita com HTTP 500. Os payloads reais vão associados a esses enums genéricos, despachados via API de comandos do Traccar.
* **`last_seen_at` (watchdog de inatividade)**: sempre preencha com o horário de recebimento real no servidor (`now`/`NOW()`). Use `gpsTime`/`pingTime` **apenas** no histórico de posições — evita que divergência de relógio do chip GPS force o tracker para offline erroneamente.
* **Casting de Tipos ENUM no PostgreSQL**: ao escrever queries SQL de atualização dinâmica (como expressões `CASE WHEN ...` no Javascript) em colunas que usam tipos ENUM (por exemplo, a coluna `status` com tipo customizado `"TrackerStatus"`), o PostgreSQL exige o casting explícito de tipo (ex: `::"TrackerStatus"` ou `CAST(... AS "TrackerStatus")`). Sem isso, o banco rejeitará a escrita com o erro `column is of type <Enum> but expression is of type text`.
* **Watchdog de Inatividade (Status 'sleeping' vs 'offline'):**
  * **Problema:** O watchdog que move trackers de `online` para `sleeping` (ignição desligada) ou `offline` (ignição ligada) nunca limpava o status `'sleeping'`. Dispositivos inativos há dias permaneciam "em descanso" indefinidamente.
  * **Regra:** Dispositivos com status `'sleeping'` (em standby/garagem) há mais de 12 horas sem pings devem ser reclassificados como `'offline'` (exibidos como OFF no mapa, limpando o banner de descanso). O loop periódico do watchdog do backend deve rodar essa verificação SQL secundária utilizando o casting explícito de ENUM (`'offline'::"TrackerStatus"`).

---

## 10. Robustez Visual e Manipulação de Mídia

* **Imagens em Base64**: ao decodificar fotos vindas do banco (`base64Decode(url.split(',').last)`) para `Image.memory`, envolva sempre em `try-catch` e forneça `errorBuilder`/fallback visual seguro (ícone padrão) para strings truncadas ou malformadas.
* **Imagem de serviço em cards de agendamento**: posicione a imagem à direita com `FractionallySizedBox(widthFactor: 0.45)` (ou similar) e aplique `ShaderMask` com gradiente linear para transparência à esquerda, preservando contraste do texto.
* **Nomes de perfil a partir de e-mail**: se o nome vindo do backend (`profileDataProvider`/`userContextProvider`) for um e-mail completo (contém `@`), exiba apenas a parte local com a primeira letra maiúscula (ex.: `joao@barberflow.com` → `Joao`) em headers e menus de avatar.

---

## 11. Higiene de Código e Arquitetura Modular do Servidor

* **Arquivos órfãos**: evite deixar patches parciais, scripts de teste antigos ou migrações provisórias soltos na raiz/subdiretórios de produção. Faça limpeza periódica e remova dependências ociosas de `pubspec.yaml` e `package.json`.
* **Emulador Convex (`convex_emu.js`)**: mantenha como hub de roteamento enxuto, delegando `/query`, `/mutation`, `/action` para submódulos em `servidor/src/routes/` (`grill_routes.js`, `barber_routes.js`, `tracker_routes.js`, `billing_routes.js`). Use mapeamento por objeto (`const queryHandlers = { ... }`) em vez de blocos `if-else` gigantes.

---

## 12. Redirecionamento HTTP → HTTPS no Dart

* **Perda de `Authorization` em redirecionamentos**: a lib `http` do Dart remove o header `Authorization` automaticamente quando há redirecionamento (ex.: HTTP → HTTPS).
* **Regra**: normalize sempre as URLs no cliente (ex.: `ConvexClient`, ou após buscar config dinâmica do backend) forçando `https://` **antes** de disparar a requisição, evitando perda silenciosa de token/falha de autenticação.
* **Resolução de Protocolo no Emulador de Storage**: Ao gerar URLs absolutas para uploads ou recuperação de arquivos (ex: `auth:generateUploadUrl` ou `files:getUrl`), implemente a função `getBaseUrl(req)`. Se o host não contiver `localhost` ou IPs locais (como em produção `api.fgaos.com.br`), o protocolo **deve ser forçado para HTTPS** (`https://`), prevenindo bloqueios de CORS e mixed-content.

---

## 13. ADB, Ciclo de Vida do App e Application IDs

* **Application IDs por flavor**:
  | Flavor | Nome | Application ID |
  |---|---|---|
  | `tracker` | SentinelaGPS | `com.sentinelagps.tracker` |
  | `grillflow` | GrillFlow | `com.example.flow_os.grillflow` |
  | `barberflow` | Agenda OS | `com.example.flow_os` |
  | `admin` | FGA Group Admin | `com.example.flow_os` |

  > ⚠️ **Atenção**: Agenda OS (`barberflow`) e FGA Group Admin (`admin`) aparecem com o **mesmo** application ID (`com.example.flow_os`) na documentação original. Se ambos forem instalados no mesmo dispositivo, um sobrescreverá o outro. Confirme se isso é intencional (mesmo pacote, builds distintas) ou se o ID do `admin` precisa de um sufixo próprio antes de usar os comandos abaixo em produção.

* **Comandos úteis**:
  ```bash
  # Listar dispositivos conectados
  adb devices

  # Forçar fechamento (Force Stop)
  adb -s <device_id> shell am force-stop <application_id>

  # Reabertura limpa via Launcher (Monkey) — mais robusto que abrir a Activity diretamente
  adb -s <device_id> shell monkey -p <application_id> -c android.intent.category.LAUNCHER 1

  # Simular reinicialização rápida (fechar + reabrir)
  adb -s <device_id> shell am force-stop <application_id> && sleep 2 && adb -s <device_id> shell monkey -p <application_id> -c android.intent.category.LAUNCHER 1
  ```

---

## 14. SharedPreferences e Estado de Autenticação

* **Sincronização de flags de segurança**: sempre que o app alterar estados críticos (ex.: conclusão da troca obrigatória de senha, `needs_password_change`), persista a mudança em `SharedPreferences`, **além** do estado em memória (Riverpod).
* **Regra**: nunca atualize apenas `ref.read(...).state = false`. Sem persistir localmente, um restart recarrega o valor antigo do storage e causa regressão (ex.: redirecionamento repetido para a tela de troca de senha).
* **Unificação de Chave de Sessão (Token)**: Todos os sabores de aplicativos do ecossistema que utilizam autenticação compartilhada (como `fitflow`) devem utilizar obrigatoriamente a chave de token `'auth_jwt_token'` em seus respectivos serviços de autenticação local (ex: `AuthService`), garantindo que o estado de login seja compartilhado perfeitamente com o painel FGA Group Admin.
* **Higiene de Sessão no Logout**: A limpeza de sessão local (`_clearLocalSession`) deve varrer e remover ativamente todas as chaves de perfil salvas em `SharedPreferences` que terminam com sufixos de dados pessoais (ex: `profile_name`, `profile_username`, `profile_email`, `profile_phone`, `profile_image_path`) para todos os flavors do ecossistema. Isso evita que dados sensíveis de uma conta vazem para a próxima sessão de login no mesmo aparelho físico.

---

## 15. Versionamento de Builds (Play Store / App Store)

* **Contexto**: o dashboard nativo (`central/`, `FlutterActions.GetBuildNumberAsync`) define `versionCode` dinamicamente pelo total de commits (`git rev-list --count HEAD`), mesma lógica que o antigo `run.sh` (removido). Trocar de branch ou gerar build sem novos commits pode resultar em código de versão igual/menor ao já publicado, causando rejeição.
* **Se houver rejeição por conflito de versão**:
  1. Criar um commit temporário/definitivo para incrementar o contador; **ou**
  2. Sobrescrever manualmente o `--build-number` em `FlutterActions.cs` para um valor maior; **ou**
  3. Rodar a build manual passando o parâmetro explicitamente:
     ```bash
     flutter build appbundle --flavor tracker -t lib/main_tracker.dart --build-number=XX
     ```

---

## 16. Execução de SQL na VPS

* **`psql` não está no PATH** do shell da VPS. Execute sempre via `docker exec` no container do Postgres:
  ```bash
  docker exec flowos-postgres psql -U flowos_user -d db_guardian -c "SQL;"
  ```
* **Via MCP `fgaos-vps`**: use o endpoint `vps_run_command` encapsulando o comando `docker exec` acima.
* **Rede corporativa bloqueando porta 22 (SSH)**: envie um `POST` para `https://api.fgaos.com.br/mcp/exec` com header `Authorization: Bearer <MCP_SECRET_TOKEN>` (do `.env` local) e body:
  ```json
  {"tool": "vps_run_command", "arguments": {"command": "<COMANDO_DOCKER>"}}
  ```
* **Padrão curl completo para acesso MCP via terminal local**:
  ```bash
  MCP_TOKEN=$(grep MCP_SECRET_TOKEN servidor/.env | cut -d'"' -f2)
  
  # Executar comando shell:
  curl -sk -X POST "https://api.fgaos.com.br/mcp/exec" \
    -H "Content-Type: application/json" \
    -H "Authorization: Bearer $MCP_TOKEN" \
    -d '{"tool": "vps_run_command", "arguments": {"command": "pm2 list"}}' \
    | python3 -c "import sys,json; d=json.load(sys.stdin); c=d.get('content',[]); t=c[0]['text'] if c else '{}'; o=json.loads(t); print(o.get('stdout','') + o.get('stderr',''))"
  
  # Ler arquivo da VPS:
  curl -sk -X POST "https://api.fgaos.com.br/mcp/exec" \
    -H "Content-Type: application/json" \
    -H "Authorization: Bearer $MCP_TOKEN" \
    -d '{"tool": "vps_read_file", "arguments": {"path": "/root/servidor_tcp/src/server.js"}}' \
    | python3 -c "import sys,json; d=json.load(sys.stdin); c=d.get('content',[]); t=c[0]['text'] if c else '{}'; o=json.loads(t); print(o.get('content',''))"
  ```
* **Ferramentas disponíveis no `/mcp/exec`**: `vps_run_command` (shell), `vps_read_file` (leitura), `vps_write_file` (escrita). Qualquer outra ferramenta retorna 404.
* **Formato de resposta**: o retorno é `{ content: [{ type: 'text', text: JSON.stringify({ stdout, stderr }) }] }` — sempre deserializar duas vezes (JSON externo → JSON interno).
* **Exemplo de UPDATE**:
  ```bash
  docker exec flowos-postgres psql -U flowos_user -d db_guardian -c "UPDATE ecosystem_configs SET video_url = NULL WHERE ecosystem = 'barber_flow';"
  ```
* **Queries rápidas em lote (Bypass de SSH por API Convex)**:
  Se o túnel SSH estiver indisponível e você precisar apenas ler ou diagnosticar tabelas (como trackers, histórico de posições, logs ou faturas), pode consultar diretamente a API HTTP do emulador Convex da VPS (`https://api.fgaos.com.br/api/query`) assinando um JWT de admin com a chave secreta local (`CHANGE_ME_IN_PRODUCTION`):
  ```javascript
  import jwt from 'jsonwebtoken';
  const token = jwt.sign(
    { email: 'admin@flowos.com', role: 'flowos_admin', app: 'flowos' },
    process.env.JWT_SECRET || 'CHANGE_ME_IN_PRODUCTION',
    { expiresIn: '1h' }
  );
  const response = await fetch('https://api.fgaos.com.br/api/query', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'X-App-Flavor': 'flowos',
      'Authorization': `Bearer ${token}`
    },
    body: JSON.stringify({ path: 'gt_trackers:list', args: {} })
  });
  const data = await response.json();
  console.log(data.value);
  ```

---

## 17. Troca de Logo de Flavor e Ícones Nativos

* **Regra**: ao trocar a logo de um flavor (novo PNG em `assets/logos/<flavor>/`), regenere os launcher icons nativos:
  ```bash
  dart run flutter_launcher_icons -f flutter_launcher_icons-<flavor>.yaml
  ```
  Isso atualiza `android/app/src/<flavor>/res/mipmap-*/` e `drawable-*/`, refletindo a nova logo também na splash nativa.
* **Sem essa etapa**, a splash nativa continua mostrando a logo antiga mesmo após hot reload/restart.

---

## 18. Rastreadores: Traccar & Protocolo GT06/J16

* **Registro de IMEI em tempo real**: ao criar (`gt_trackers:create`) ou atualizar IMEI (`gt_trackers:update`), o backend Convex deve disparar imediatamente `registerImeiInTraccar` em background — evita rejeição do hardware com `WARN: Unknown device`.
* **Configuração de servidor via SMS**: priorize o IP direto da VPS (`167.172.136.42`) ou subdomínios com registro `A` propagado (ex.: `api.fgaos.com.br`). Evite domínio raiz sem registro `A` ativo — causa falha silenciosa de conexão GPRS.
* **Cache de "Unknown Device"**: se o IMEI foi cadastrado/atualizado mas o Traccar continua rejeitando, reinicie o container para limpar o cache:
  ```bash
  docker compose restart traccar
  ```
* **De-duplicação de posições no playback**: descarte pontos consecutivos com variação geográfica menor que **~1,5 m** (`latDiff < 0.000015` e `lngDiff < 0.000015`), independentemente da velocidade informada, para evitar playback travado/repetitivo.
* **Comandos de Bloqueio/Desbloqueio (J16)**: o rastreador J16 não responde aos comandos padrão `engineStop` e `engineResume` do Traccar (que utilizam `DYD,000000#`). Os comandos físicos corretos para o bloqueio e desbloqueio do motor no J16 são `RELAY,1#` e `RELAY,0#`, respectivamente. No `traccar_commands.js`, mapeie sempre `block_engine` e `unblock_engine` para o tipo de comando `'custom'` do Traccar, passando o comando de texto no atributo `data` (ex: `attributes: { data: 'RELAY,1#' }`).
* **Mapeamento de sinal GSM/RSSI (GT06/J16, porta 5000)**: o protocolo transmite RSSI em escala **0–4** (4 = excelente). Ao converter para a escala de 0–5 barras do app, detecte valores ≤ 4 e mapeie proporcionalmente (4→5, 3→4, 2→3, 1→2, 0→0). **Nunca** aplique a escala CSQ padrão (0–31) ou dBm direto — isso rebaixa permanentemente o sinal para "Fraco" (1 barra).
* **Sincronização do Estado `sleeping`**: o estado `'sleeping'` (modo descanso de ignição desligada) é suportado no frontend do Sentinela GPS e exibido em banners/dashboard. Certifique-se sempre de que o tipo ENUM `TrackerStatus` no banco do PostgreSQL e no arquivo `schema.prisma` contenha a opção `sleeping`, evitando quebras de validação de dados em heartbeats e rotinas de watchdog.

---

## 19. Uploads de Mídia: Limites no Nginx/Express

* **Sintoma mascarado**: no Flutter Web, upload de mídia acima do limite do Nginx (`client_max_body_size`, padrão `1M`) retorna `413 Request Entity Too Large` **sem headers de CORS** — o navegador bloqueia a resposta e o Flutter só vê `ClientException: Failed to fetch`, escondendo a causa real.
* **Diagnóstico**: em erros de rede genéricos no upload, teste o endpoint externamente (`curl`/Postman) para inspecionar headers e código HTTP bruto.
* **Configuração recomendada**: mantenha o limite do Nginx em pelo menos `15m` em `/etc/nginx/sites-available/fgaos-api`.
* **Backup de config**: mantenha cópia atualizada em `servidor/nginx/fgaos-api.conf` no repositório, para não perder o limite de upload em execuções de setup completo (`--full-setup`).

---

## 20. Regras Específicas do Sentinela GPS

* **Ocultação de equipamentos pendentes**: rastreadores com `lifecycleStatus != 'instalado'` (`configurado`, `estoque`) não aparecem em telemetria/operação ativa (Mapa, Histórico, Comandos, carrossel, notificações de ignição/FCM). Aparecem apenas na lista geral de Veículos como "Aguardando Instalação" (ciano neon); o clique deve ser interceptado com um `SnackBar` informativo, sem redirecionar ao mapa.
* **Conta de teste do arquiteto (`franciscoassis@gmail.com`)**: deve ser tratada como cliente normal (não-admin) para rastreamento — evita ver veículos de outros usuários.
  * Backend (`convex_emu_core.js`): `isTrackerAdmin` deve retornar `false` para esse e-mail.
  * **Prevenção de Escalação de Privilégios**: No backend, nunca verifique se um usuário é administrador comparando partes do seu e-mail (ex: `email.includes('admin')`). Um usuário malicioso poderia se registrar com o e-mail `assis_admin@gmail.com` e obter acesso administrativo à frota alheia. Sempre consulte a coluna `role` na tabela `auth_users` e use um helper como `isTrackerAdmin(email)`.
  * Frontend: `trackingStreamProvider` deve filtrar localmente, mostrando apenas os veículos associados a esse e-mail quando ele estiver logado.
* **Rede corporativa bloqueando SSH/SFTP**: priorize soluções de contorno no frontend local (filtros em tempo de execução) para testes imediatos no emulador, sem deixar de atualizar os arquivos correspondentes no servidor no workspace para deploy posterior.
* **Fluxo de Faturamento Automático (Sem Renovação Manual)**:
  * O faturamento do Sentinela GPS é gerado automaticamente pelo backend (mensalidades futuras são criadas como `'pending'` com `due_date` para dali a 30 dias após o pagamento da anterior).
  * O frontend (`guardian_billing_screen.dart`) não deve permitir a criação avulsa de mensalidades manuais. Caso não existam faturas pendentes, a tela de faturamento deve exibir que a assinatura está ativa/em dia, sem botões de pagamento.
  * A lista de faturas na tela do Guardian deve exibir apenas as faturas pendentes (`status == 'pending'`), apontando o vencimento futuro.
  * Para efetuar o pagamento de uma fatura pendente, o frontend deve enviar o `existingInvoiceId` da fatura. No backend, a mutation `gt_billing:createPayment` deve receber esse ID e realizar o `UPDATE` das chaves de pagamento Pix (`payment_id`, `qr_code`, `qr_code_base64`, etc.) diretamente na fatura correspondente, impedindo a duplicação ou geração de novas faturas redundantes no banco.

---

## 21. Resiliência Local, Web (Next.js) e Tipagem Estrita

* **Local Demo Mode**: em integrações locais no Next.js (`pagina/`) que dependam de túnel SSH (porta 5432) até o Postgres da VPS, trate sempre o erro `ECONNREFUSED` e chaveie automaticamente para um **Local Demo Mode** com dados mockados de alta fidelidade (profissionais, serviços, assinaturas), mantendo UI e formulários funcionais offline.
* **Framer Motion**: em componentes client do Next.js com animações, importe sempre `"framer-motion"` (não o pacote `"motion"`), para evitar falhas de exportação no Turbopack.
* **Shadcn `Calendar` (react-day-picker v9)**: use cast `as any` no objeto `classNames` para contornar divergência de chaves entre a versão original do Shadcn e a versão atualizada da lib, evitando bloqueio do build pelo linter.

---

## 22. Invariantes de Layout Flutter, Share e Command Center

* **Sem abreviações CSS-like em `EdgeInsets`**: nunca use `py`, `px`, `my`, `mx`. Use sempre `vertical`/`horizontal`:
  ```dart
  EdgeInsets.symmetric(horizontal: 10, vertical: 4)
  ```
* **Sem abreviações em constantes**: o nome correto é `MainAxisAlignment.spaceBetween` (não `.between`).
* **`share_plus`**: nunca chame `SharePlus.share(...)` estaticamente (quebra em várias versões do pacote). Use sempre `Share.share(text, {subject})`.
* **Command Center & Dashboards (Sentinela GPS)**:
  * Novos fluxos/atalhos administrativos devem seguir o padrão visual existente — cartões de módulo na `SliverGrid` de `filteredModules`, redirecionando para a tela filha correspondente. Evite widgets de link direto ou cards flutuantes fora do padrão, a menos que explicitamente solicitado.
  * **Saudação e Nome de Usuário**: Ao exibir o nome do usuário em cabeçalhos (Headers) próximos a pods de atalhos ou botões, sempre extraia e utilize **apenas o primeiro nome** (via `userName.split(' ').first`) para economizar largura e evitar estouros horizontais (`RenderFlex overflow`) em telas de celulares menores.
  * **Resiliência a Overflows no Topo**: Evite adicionar textos longos decorativos ou de telemetria estática (como `SYS: ONLINE // GSM SECURE LINK` ou `PAINEL DE TELEMETRIA ATIVA`) nas seções do topo ou cabeçalho. Mantenha os headers limpos, deixando que os dados se concentrem nos cards principais de controle e telemetria ativa.
  * **Identidade Sci-Fi / Cyberpunk Consistente**: Para telas e fluxos complexos, substitua os loaders circulares/lineares genéricos por telas de carregamento holográficas (`HolographicLoader` com respiração de opacidade, contorno circular e sombras pulsantes).
  * **Micro-animações e LED de Status**: Integre cliques táteis elásticos usando `TouchScaleEffect` em cards e botões secundários importantes, e decore os cantos superiores de cards de menu ativo com o `StatusPulseLed` piscante para indicar funcionalidade operacional viva.

---

## 23. Push Notifications (FCM Topics)

* **Estratégia**: em vez de armazenar tokens FCM por dispositivo, a plataforma usa **tópicos** do Firebase para rotear notificações.
* **Frontend (`Flavor.tracker`)**: inscreva-se dinamicamente nos tópicos `/topics/vehicle_<vehicleId>` para cada veículo da conta (gerenciado em `ignition_listener.dart`).
* **Backend**: dispare notificações de ignição/telemetria direcionando ao tópico `vehicle_<vehicleId>` do veículo correspondente.
* **Firebase Admin SDK opcional**: `serviceAccountKey.json` deve ficar na raiz do servidor. Se ausente, logue um warning (`[FCM] ⚠️ Arquivo serviceAccountKey.json não encontrado`) e **continue** executando normalmente, sem interromper API/fluxo de dados.

---

## 24. Gerenciamento de Vídeos e Assets de Abertura (Splash/Login)

* **Casing e Case-Sensitivity de Assets**: O Linux e os builds do Flutter tratam nomes de arquivos como estritamente case-sensitive. Declarações em `pubspec.yaml` devem bater **exatamente** com a capitalização no disco (ex.: `assets/videos/abertura-sentinelaGPS.mp4` com "GPS" em maiúsculo). Caso contrário, a build/análise do Flutter irá falhar apontando erro de asset inexistente (`asset_does_not_exist`).
* **Mapeamento de Vídeos por Flavor**: Cada nicho (flavor) deve carregar seu respectivo vídeo. Nunca compartilhe a mesma string de asset entre flavors distintos que possuam identidades visuais diferentes:
  - `Flavor.barber` (Agenda OS) -> `assets/videos/abertura-agendaOS.mp4` (ou respectivo local/remoto).
  - `Flavor.tracker` (Sentinela GPS) -> `assets/videos/abertura-sentinelaGPS.mp4`.
* **Erros de Hot Restart após Alterações de Assets**: Ao renomear, mover ou alterar a lista de arquivos declarados no `pubspec.yaml` de um app Flutter em execução, o daemon do Flutter perde a referência dos arquivos antigos no disco. Nesses cenários, deve-se:
  1. Parar a execução atual (`q`).
  2. Rodar `flutter clean` dentro da pasta `frontend/`.
  3. Rodar `flutter pub get`.
  4. Reiniciar a aplicação: `flutter run --flavor <flavor> -t lib/main_<flavor>.dart` dentro de `frontend/`, ou usar a ação "Iniciar frontend" do dashboard nativo (`central/`).

---

## 25. Diretrizes Específicas do FitFlow

* **Registro de Assets**: Imagens de fundo genéricas ou específicas (como `assets/capas/background.png`) devem ter seu diretório pai registrado explicitamente na lista de `assets` do `pubspec.yaml` (ex: `- assets/capas/`). Sem essa declaração, o Flutter Web/Mobile falhará ao carregar o asset com um erro `Unable to load asset`.
* **Handlers de Queries/Mutações no Backend**: Sempre que novas telas ou componentes forem adicionados ao FitFlow que consultam o backend, as queries correspondentes devem ser registradas nos objetos `fitflowQueries` e `fitflowMutations` em `servidor/src/routes/fitflow_routes.js` para evitar erros 404 em tempo de execução no cliente.

---

## 26. Configuração de Novos Flavors no Android (Google Services & AAPT)

* **Regra do `google-services.json`**: Ao adicionar ou executar um novo flavor do Android no Flutter (como `fitflow` ou futuros apps), você deve obrigatoriamente garantir que o `applicationId` configurado em `build.gradle.kts` possua um cliente correspondente registrado no array `client` do arquivo `google-services.json` (localizado em `frontend/android/app/google-services.json`).
  * Caso não haja integração real do Firebase ainda, crie um bloco de cliente fictício no JSON reutilizando as chaves existentes e apenas ajustando o `package_name` e o hash do `mobilesdk_app_id` (com 22 caracteres hexadecimais únicos no final). Isso evita o erro: `No matching client found for package name '...' in google-services.json`.
* **Recurso `app_name` obrigatório (AAPT)**: Como o `AndroidManifest.xml` principal (`frontend/android/app/src/main/AndroidManifest.xml`) usa a propriedade `android:label="@string/app_name"`, todo flavor Android deve possuir sua respectiva pasta de recursos contendo a string de definição.
  * Crie o arquivo `frontend/android/app/src/<flavor_name>/res/values/strings.xml` contendo:
    ```xml
    <?xml version="1.0" encoding="utf-8"?>
    <resources>
        <string name="app_name">NomeDoApp</string>
    </resources>
    ```
  * Sem isso, a build falhará na etapa de empacotamento com o erro: `AAPT: error: resource string/app_name not found`.

---

## 27. Preservação de Scripts de Diagnóstico e Consultas Auxiliares

* **Proibição de Deleção de Scripts de Diagnóstico**: Todos os scripts de consulta ao banco de dados, testes e ferramentas auxiliares criados durante sessões de desenvolvimento (ex: consultas de permissões, checagens de IMEI, consultas de usuários) **nunca devem ser excluídos** após a conclusão das tarefas.
* **Organização no Workspace**:
  * Guarde e organize esses scripts dentro do diretório `/servidor/scripts/` com nomes explicativos do que realizam.
  * Sempre utilize a extensão de arquivo correta e prefira o formato ESM (JavaScript `.js` com `import` utilizando o `pool` centralizado de `../src/db.js`) para casar com o padrão arquitetural do projeto.

## 28. Estrutura de Pastas do Monorepo e do Servidor

### Raiz do Monorepo (`fgaos/`)
```
fgaos/
├── frontend/          → Flutter multi-flavor (BarberFlow, SentinelaGPS, GrillFlow, FitFlow, AutoFlow, Admin)
├── servidor/          → Backend Node.js (fonte local espelhado em /root/servidor_tcp/ na VPS)
├── pagina/            → Landing page Next.js
├── grillflow-csharp/  → GrillFlow desktop .NET (PDV Windows)
├── infra/             → Configs Firebase: google-services.json, sentinelaGPS.json, grillflow.json
├── docs/              → manuais/, conteúdo/, templates/ (documentação de negócio)
├── arquivos/          → arquivos operacionais diversos
└── .agents/           → memória e skills do agente
```

### Scripts do Servidor (`servidor/scripts/` ↔ `/root/servidor_tcp/scripts/` na VPS)
```
scripts/
├── setup/       → Provisionamento VPS: 00_master_setup.sh até 05_setup_traccar.sh, backup_postgres.sh
├── admin/       → Utilitários: create_admin.js, simulador_j16.js, simulador_moto.js, mcp-bridge.js
├── diagnostics/ → Consultas de diagnóstico: query_*.js, check_*.js, test_email.js
└── migrations/  → ALTER TABLE avulsos (.cjs)
```

* **Regra**: **Nunca** criar scripts avulsos na raiz de `servidor/scripts/` (local) nem em `/root/servidor_tcp/scripts/` (VPS). Sempre escolher a subpasta correta.
* **Sincronismo VPS ↔ Local**: ao criar/mover scripts na VPS manualmente, versionar o mesmo arquivo localmente para manter o repositório como fonte da verdade.

---

## 29. Gestão de Assets e Otimização de Tamanho de Builds (APKs/Web)

* **Otimização de Imagens de Capas e Backgrounds**:
  - Imagens de fundo e capas que não necessitam de transparência devem ser mantidas na resolução máxima de 1280px e salvas com compressão JPG (qualidade ~75%).
  - **Preservação de Extensões (Hacks de Compatibilidade):** Para simplificar o desenvolvimento e evitar a edição de dezenas de caminhos no código Dart, converta imagens PNG para JPG de verdade, mas grave-as mantendo a extensão `.png` (ex: usando `convert src -resize 1280x1280\> -strip -background white -flatten -quality 75 jpg:dest.png` do ImageMagick). O motor de imagem do Flutter decodifica o arquivo com base nos bytes mágicos e renderizará o arquivo JPEG com extensão `.png` sem erros.
* **Filtragem Dinâmica de Assets por Flavor**:
  - O Flutter empacota todos os assets listados globalmente no `pubspec.yaml` no APK/PWA de qualquer flavor compilado, gerando peso morto desnecessário.
  - Sempre que compilar o projeto para mobile ou web, utilize o script de filtragem `node scripts/filter_assets.js <flavor>` antes do build do Flutter e rode `node scripts/filter_assets.js restore` logo após o build (ou capture falhas usando o `trap` do bash) para restaurar o `pubspec.yaml` original e manter o repositório do Git limpo.
* **APKs Individuais com `--split-per-abi`**:
  - Para reduzir significativamente o tamanho final do download para os clientes (de ~80MB para ~32MB), evite gerar um "fat APK". Adicione a flag `--split-per-abi` ao build do Flutter para gerar pacotes separados por arquitetura de CPU (ex.: armeabi-v7a, arm64-v8a):
    ```bash
    flutter build apk --split-per-abi --flavor <flavor> -t <entrypoint> --release
    ```

---

## 30. Diagnóstico e Otimização do Ambiente de Desenvolvimento Local (Linux)

* **Problema de Lentidão e Travamento Total:**
  - Quando o desenvolvedor roda o ambiente de desenvolvimento local (IDE com IA como Trae/Cursor, Google Chrome com múltiplos perfis, compilação do Flutter/Next.js e emulação/conexão de dispositivos via USB) e o computador fica lento ou congela por completo (exigindo reinicialização forçada no botão de energia).
* **Causa Raiz:**
  - Esgotamento de RAM física (16 GB ou menos) sob carga pesada de desenvolvimento.
  - Arquivo de Swap padrão do sistema muito pequeno (ex: 2 GB), causando *thrashing* (leitura/escrita incessante de páginas de memória no SSD).
  - Limites de inotify muito baixos do sistema operacional Linux para monitorar alterações em grandes árvores de diretórios (como `node_modules`, `build/` e `.git`), fazendo a IDE estressar a CPU.
* **Diretrizes e Correções Obrigatórias:**
  1. **Ajuste de Swap e ZRAM:**
     - Instalar o pacote `zram-config` para criar swap compactado direto na RAM com prioridade maior (`prio=5` ou superior).
     - Aumentar o `/swapfile` físico no SSD para **8 GB** com prioridade menor (`prio=-2`) como garantia de segurança.
  2. **Configuração de Swappiness:**
     - Reduzir `vm.swappiness` para `10` no `/etc/sysctl.conf` para forçar o uso da RAM física e evitar o uso prematuro do SSD.
  3. **Limites de Monitoramento da IDE (Inotify):**
     - Configurar `fs.inotify.max_user_watches=524288` e `fs.inotify.max_user_instances=512` no `/etc/sysctl.conf` para evitar que a IDE perca a capacidade de monitorar arquivos e consuma 100% da CPU.
  4. **Proteção Anti-Congelamento (OOM Daemon):**
     - Instalar e ativar o serviço `earlyoom` para encerrar de forma limpa o processo que estourou a memória (como uma aba inativa do Chrome), impedindo que o sistema operacional inteiro trave.

---

## 31. Diretrizes Específicas do AutoFlow

* **Origem do produto**: AutoFlow (gestão de revenda de veículos — estoque, custos, FIPE, vendas parceladas, cobrança, financeiro) nasceu como app separado (React/Vite + Convex, em `autoflow/`) e foi reescrito como flavor Flutter (`Flavor.autoflow`) + módulo Express/Postgres (`db_autoflow`), no mesmo espírito da migração do FitFlow. O app Vite/Convex original continua existindo só para o ferramental interno de CRM/validação/editorial da equipe AutoFlow — **não** é mais o produto entregue ao lojista.
* **Stack, ao contrário do FitFlow**: AutoFlow usa a pilha **compartilhada** (`core/router/router.dart`, `core/auth/auth_service.dart`, `core/network/convex_client.dart`), igual a BarberFlow/GrillFlow/Tracker — não tem router/auth isolados como o FitFlow. Login e sessão passam pelo `/auth/login` genérico (`servidor/src/auth.js`); as roles são `autoflow_admin`/`autoflow_employee` (mapeadas em `APP_ROLES`/`CAN_CREATE`/`ROLE_APP` no backend e em `kAppRoles` no Flutter, `core/auth/auth_service.dart`).
* **Criação de revenda (tenant)**: como o `/auth/register` compartilhado é admin-only, o cadastro self-service de uma nova revenda usa a mutation própria `auth:registerAgencyOwner` em `servidor/src/routes/autoflow_routes.js` (cria `auth_users` + `auto_agencies` + `user_app_access` num fluxo só) — ela não passa pelo `/auth/login` genérico até o primeiro login seguinte.
* **Resolução de tenant por request**: todo handler de `autoflow_routes.js` chama `getAutoflowUser(req)`, que resolve `agency_id` a partir do e-mail do JWT compartilhado via a tabela local `auto_users` (mirror de `auth_users`), no mesmo padrão do `getFitflowUser`. Novo handler que esquecer de chamar `getAutoflowUser`/`requireAgency` vaza dados entre revendas.
* **Registro de handlers**: assim como no FitFlow, qualquer tela nova que chame o backend precisa ter a query/mutation/action correspondente registrada em `autoflowQueries`/`autoflowMutations`/`autoflowActions` (mapas `"namespace:action"` string-based, sem checagem em tempo de compilação) — esquecer = 404 silencioso em runtime.
* **FIPE**: proxy direto para `fipe.parallelum.com.br/api/v2` (sem cache) em `autoflowActions['fipe:*']`. Sem token configurado (`FIPE_API_TOKEN`), o limite é 500 requisições/dia — atenção em uso de demonstração intenso.
* **InfinityPay**: a integração (`servidor/src/infinitypay.js`, tabelas `auto_infinitypay_accounts`/`auto_payment_charges`/`auto_payment_webhook_events`, webhook em `/api/webhooks/infinitypay`) foi implementada seguindo o padrão de fetch direto do `mercadopago.js`, mas **não foi validada com credenciais reais** — confirmar endpoints/payload exatos na documentação oficial da InfinityPay antes de habilitar em produção.
* **Escopo deliberadamente fora do Flutter**: o wizard de onboarding em chat, a landing page pública por revenda e o painel interno de CRM/validação/editorial do app Vite original **não** foram portados — permanecem só no Convex antigo.
* **Rota de configurações**: `Flavor.autoflow → /admin/perfil` (ver `flow_command_center_header.dart` e a tabela do item 9) — registrada no router **compartilhado** (`core/router/router.dart`), diferente do FitFlow que usa essa mesma URL só no seu router isolado.
* **Pendente (não feito nesta leva)**: flavor Android nativo (`android/app/src/autoflow/` + entrada em `google-services.json`) não foi criado — necessário antes de gerar um APK real via `build_client.sh ... --ecosystem autoflow apk`. Rodar via `flutter run -t lib/main_autoflow.dart -d chrome` (web) funciona sem essa etapa.