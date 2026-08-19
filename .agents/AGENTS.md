# Diretrizes Técnicas do Workspace - FlowOS (Flutter & PWA)

Este arquivo documenta as regras técnicas obrigatórias de desenvolvimento para garantir a performance do PWA e a compatibilidade com a versão recente do SDK do Flutter instalada na máquina do desenvolvedor.

---

## 🚀 1. Compilação do Flutter Web e PWA
* **Remoção da Flag Obsoleta `--web-renderer`**: O SDK do Flutter instalado no ambiente (versão 3.22/3.24+ ou superior) descontinuou e removeu por completo a flag `--web-renderer html/canvaskit` da linha de comando. 
  - **Regra**: Nunca use a flag `--web-renderer` em comandos de build ou scripts no shell. Deixe que o Flutter determine o renderizador apropriado automaticamente ou use as novas diretrizes do SDK (como `--wasm` quando aplicável).
  - **Regra**: Para compilar ou testar a build web localmente de forma manual, especifique sempre o entrypoint do flavor desejado com a flag `-t lib/main_<flavor>.dart` (ex: `flutter build web -t lib/main_barber.dart`), uma vez que o arquivo padrão `lib/main.dart` não é utilizado no ecossistema.

---

## ⚡ 2. Prevenção de Out Of Memory (OOM) no Flutter Web
* **Descarte de Imagens e Gravações de Canvas (Marcadores Dinâmicos)**: No Flutter Web, o uso de `PictureRecorder` e desenho em `Canvas` para renderizar marcadores de mapa aloca memória gráfica nativa na GPU do navegador móvel (`ui.Image` e `ui.Picture`).
  - **Regra**: Sempre chame o método `.dispose()` em todas as instâncias temporárias de `ui.Image` e `ui.Picture` logo após a extração dos bytes com `toByteData()`. A falta desse descarte causa um vazamento severo de memória RAM, provocando o crash e reinicialização automática do PWA no celular.
  - **Exemplo obrigatório de descarte**:
    ```dart
    final picture = recorder.endRecording();
    final img = await picture.toImage(width, height);
    final data = await img.toByteData(format: ImageByteFormat.png);
    
    // Liberação síncrona obrigatória de memória na GPU do navegador
    picture.dispose();
    img.dispose();
    ```

---

## 🎨 3. Estilização de Safe Areas e Barras de Status PWA
* **Prevenção de Topo Branco no Celular**: Ao configurar barras de status do celular transparentes (como `black-translucent` no iOS), o navegador do celular pode expor o fundo padrão branco da página web na área de segurança do topo (Safe Area) se o corpo do HTML não tiver uma cor definida.
  - **Regra**: Sempre garanta que o arquivo `web/index.html` do projeto tenha uma regra CSS definindo explicitamente o background do `html` e do `body` com a cor escura do tema do app (ex: `background-color: #0B0C10 !important`), evitando janks visuais ou flashes brancos durante a inicialização e nas margens do app.

---

## 💎 4. Componentização Visual PWA e Responsividade
* **Uso do GlassContainer**: Para efeitos visuais de desfoque/vidro (glassmorphism) consistentes entre Web e App, o projeto possui o widget customizado `GlassContainer`.
  - **Regra**: Sempre prefira o uso do `GlassContainer` ao invés de implementar manualmente a combinação `ClipRRect` + `BackdropFilter` + `ImageFilter.blur`. Lembre-se de configurar cores de fundo distintas para web e nativo para manter a legibilidade.

* **Prevenção de Overflow Horizontal com LayoutBuilder**:
  - **Regra**: Para widgets compactos e clicáveis (como rótulos de planos ou badges em cabeçalhos) que usam `Row` com `mainAxisSize: MainAxisSize.min`, envolva o componente em um `LayoutBuilder` e o texto dinâmico em um `ConstrainedBox` limitado a `(constraints.maxWidth - delta).clamp(0.0, double.infinity)`. Isso garante que o texto mostre reticências (`TextOverflow.ellipsis`) responsivamente em telas estreitas de forma segura sem crashar o layout do RenderFlex.

* **Dimensionamento de Marcadores Táticos no Mapa**:
  - **Regra**: Para evitar que marcadores customizados do mapa fiquem gigantes na web, defina a largura lógica de maneira condicional: `(kIsWeb ? 40.0 : 64.0) * pixelRatio`.
  - **Regra**: Evite rodar animadores de transição de marcadores complexos (`_animators[id]?.animateTo(...)`) na Web, aplicando o reposicionamento direto.
  - **Regra**: No `GlassContainer`, configure a propriedade `mobileWebBgColor` com uma cor sólida e opaca (sem transparência alpha) e `nativeBgColor` com a opacidade ideal do tema. Isso evita travamentos ou queda de frame rate (janks) ao renderizar filtros de desfoque (blur) no navegador web móvel.
  - **Regra**: Evite exibir banners dinâmicos ou calcular strings complexas atualizadas constantemente sobre os marcadores (como a duração de paradas) na Web/PWA, limitando-as apenas ao ambiente nativo (`!kIsWeb`).

* **Adaptação Dinâmica de Telas Compartilhadas**:
  - **Regra**: Telas e fluxos acessados por múltiplos flavors (ex: tela de Suporte/FAQ) devem mapear e alternar dinamicamente os seus dados textuais (ex: perguntas frequentes) e sua paleta de cores Neon (ex: ciano `Color(0xFF00E5FF)` para `Flavor.tracker` / Sentinela GPS e roxo `Color(0xFF8B5CF6)` para `Flavor.barber` / BarberFlow) baseando-se no flavor ativo lido do `appConfigProvider`. Isso garante a coerência contextual e estética do produto sem duplicar código de telas.
  - **Regra**: Em fluxos e telas que lidam com termos de profissionais e serviços de beleza ou tatuagem (ex: "barbeiro", "tatuador"), use sempre o provider `businessLocalizationProvider` para recuperar os rótulos dinâmicos (ex: `loc.barberText`, `loc.barbersText`, `loc.newBarberText`, `loc.registerBarberText`, `loc.haircutCompleted`). Nunca deixe strings estáticas de termos de negócios fixadas em telas de listagem, cadastro, agendamento ou menus.
  - **Regra**: Ao exibir telas de estados vazios (empty state) causados por falta de profissionais (ex: na agenda de horários), sempre forneça uma mensagem contextualizada dinamicamente com o provider de localização e ofereça um botão de ação com atalho rápido (ex: direcionando para `/barbers/new` com o label adaptativo `loc.newBarberText`) para simplificar a jornada de inicialização do negócio do usuário.
  - **Regra**: Em métodos auxiliares ou callbacks assíncronos que ficam fora do método `build` (como ao submeter formulários em `_createBarber` ou renderizar widgets fora da árvore direta em `_buildCalendarBody`), leia a localização do negócio usando `ref.read(businessLocalizationProvider)` para evitar erros de escopo de variáveis e identificadores indefinidos.

* **Transparência de Scaffolds em Telas com FlowBackground**:
  - **Regra**: Qualquer tela que utilize ou seja envolvida pelo widget `FlowBackground` (como no ShellRoute do FGAOS) deve configurar a propriedade `backgroundColor` do seu `Scaffold` como `Colors.transparent`. Caso contrário, a cor sólida da Scaffold irá cobrir e anular o gradiente e a identidade visual animada de fundo do app.

* **Cor de Fallback Translúcida nos Cards (Glassmorphism)**:
  - **Regra**: Em blocos de navegação e cards com visual de vidro fosco (glassmorphism), utilize sempre um tom escuro e altamente translúcido como cor de fundo (ex: `const Color(0xFF0e0f14).withOpacity(0.4)` ou `withValues(alpha: 0.4)`) em vez de cinza claro ou cores sólidas. Isso garante que, enquanto as imagens de capa assíncronas carregam nos primeiros milissegundos, a interface já se apresente escura e perfeitamente integrada ao fundo do app, evitando flashes ou manchas cinza na tela.

* **Eliminação de Dependências de Imagens Externas na Inicialização**:
  - **Regra**: Nunca use URLs externas genéricas (como fotos de banco de imagens do Unsplash) para avatares padrão de usuário ou loaders. Se o usuário ativo não tiver foto de perfil, renderize um avatar dinâmico local baseado em suas iniciais (ex: primeira letra do nome centralizada) estilizado com a cor neon do flavor ativo. Isso previne que a inicialização do app trave ou exiba imagens pixeladas devido a latência ou firewalls em redes corporativas.

* **Estrutura de Layout e Restrição de Altura no Kanban (Flutter Web/Desktop)**:
  - **Regra**: Para que as colunas de um quadro Kanban utilizem `Expanded(child: ListView.builder(...))` para rolar as tarefas de forma independente mantendo o cabeçalho fixo no topo, a `Row` horizontal que agrupa as colunas deve obrigatoriamente usar `crossAxisAlignment: CrossAxisAlignment.stretch`. Isso garante que a `Row` aplique uma restrição de altura vertical às colunas, prevenindo a exceção `Viewport has unbounded height`.

* **Arrasto Ágil em Desktop vs. Mobile (Drag & Drop)**:
  - **Regra**: Em quadros Kanban ou componentes interativos para Desktop/Web, priorize o uso de `Draggable` direto ao invés de `LongPressDraggable`. O `LongPressDraggable` exige que o usuário clique e segure por vários milissegundos, o que deixa o Kanban arrastável pesado e truncado no mouse. Use `LongPressDraggable` preferencialmente em celulares para evitar conflito com o scroll vertical da tela, configurando um delay pequeno (ex: `150ms`).

* **Estilo do Feedback em Draggable (Tema e Fontes)**:
  - **Regra**: O widget de `feedback` de um `Draggable` (o clone visual do card durante o arrasto) é renderizado fora da árvore direta do `MaterialApp`. Para evitar que o texto perca a estilização ou mostre underline duplo amarelo (falha de herança de tema), sempre envolva o widget de `feedback` em um componente `Material` translúcido (ex: `Material(color: Colors.transparent, child: cardWidget)`).

* **Navegação e Botão de Voltar em Headers de Telas Secundárias**:
  - **Regra**: Toda tela Kanban específica ou tela de detalhes que for aberta a partir de outra deve exibir o botão de voltar no header. Configure o `FlowHeader` com `automaticallyImplyLeading: true` e forneça o `leading` com um `IconButton` chamando `context.pop()`.
  - **Regra**: Sempre que utilizar `context.pop()` no cabeçalho ou botões de tela, certifique-se de realizar o import obrigatório de `package:go_router/go_router.dart` no topo do arquivo para evitar erros de compilação por método `pop` não definido.

* **Estilização de Polylines no Google Maps**:
  - **Regra**: Ao desenhar trajetos ou rotas no mapa usando a classe `Polyline` do `google_maps_flutter`, nunca declare a propriedade `strokeCap`. Para obter cantos e extremidades arredondados, utilize obrigatoriamente as propriedades `startCap: Cap.roundCap`, `endCap: Cap.roundCap` e `jointType: JointType.round` para garantir compatibilidade e visual arredondado sem falhas de compilação.

---

## 🛠️ 5. Higiene do Repositório Git em Build Scripts
* **Restauração de Arquivos Temporários de Web**:
  - **Regra**: Ao rodar compilações web dinâmicas que editam títulos e logos em `web/index.html` ou `web/manifest.json`, o script deve realizar o `git checkout` dos arquivos modificados logo após a compilação (independente do sucesso ou erro da build) para manter o repositório do desenvolvedor limpo.
  - **Regra**: Se houver múltiplos entrypoints no ecossistema (GrillFlow, Agenda OS, Sentinela GPS, etc.), a build web dinâmica deve mapear o arquivo de destino (ex: `main_grillflow.dart`, `main_barber.dart`, etc.) para ajustar dinamicamente a tag `<title>`, os metadados do `manifest.json` e os ícones do aplicativo (`favicon.png`, `Icon-192.png`, etc.) antes da compilação, restaurando-os imediatamente em seguida.

* **Associação de Flavors na Exportação de Builds (APKs e AABs)**:
  - **Regra**: Em ambientes multiflavor, scripts que automatizam a compilação e a exportação de artefatos (como cópia/renomeação para a Área de Trabalho ou diretórios de deploy) devem obrigatoriamente associar e filtrar os arquivos de saída utilizando o nome do flavor específico (ex: `app-${flavor}-release.apk`). Nunca confie em buscas genéricas como `*.apk` ou arquivos padrão de build sem flavor (`app-release.apk`) quando múltiplos aplicativos compartilham o mesmo diretório de compilação, para evitar que um arquivo obsoleto de outro produto seja copiado por engano.

---

## 📅 6. Práticas do Calendário, Cache e Layouts Resilientes
* **Normalização Segura de Datas**: As datas armazenadas no banco podem variar entre o formato simplificado `YYYY-MM-DD` e ISO estendido `YYYY-MM-DDTHH:MM:SS.mmm`. Sempre utilize normalização segura (como substring de 10 caracteres ou comparação estrita de ano, mês e dia com `_isSameDay`) no frontend para evitar falhas de filtragem devido a fuso horário ou formato de string.
* **Pré-seleção Dinâmica pelo Usuário Logado**: Ao inicializar telas com dropdowns ou filtros baseados em membros/barbeiros (ex: Visão Diária do calendário), cruze o email do usuário ativo (`currentUserProvider.email`) com a lista de membros e pré-selecione a agenda do usuário logado por padrão. Isso evita a exibição de agendas vazias ou confusas na inicialização.
* **Forçar Atualização de Cache em initState**: Em telas críticas de controle de fluxo de dados (como painel de agendamentos ou transações), invalide o provider correspondente usando `ref.invalidate()` dentro de um `WidgetsBinding.instance.addPostFrameCallback` no `initState`. Isso força uma sincronização imediata com os dados mais recentes salvos na VPS.
* **Prevenção de Overflows em Modais e Diálogos**: Para conjuntos de botões em rodapés de modais ou caixas de diálogo, prefira sempre o uso de `Wrap` com `alignment: WrapAlignment.end` and `spacing` no lugar de `Row` fixos. Isso garante que os botões quebrem linha dinamicamente em telas móveis estreitas sem causar a exceção de `RenderFlex overflowed`.
* **Suporte a Serviços Compostos (Combos)**: No ecossistema BarberFlow, agendamentos podem conter múltiplos serviços agrupados e divididos pela string ` + ` (ex: 'Cabelo + Barba'). O parser no frontend deve separar esses serviços, somar os tempos de duração individuais, acumular seus preços e obter a primeira imagem de serviço válida disponível para exibição no background do bloco.
* **Prevenção de RenderFlex Overflow em Cards de Timeline**: Para cards de agendamento ou blocos de timeline com alturas variáveis calculadas a partir da duração, sempre utilize um `ListView` (com `shrinkWrap: true`, `physics: const NeverScrollableScrollPhysics()`, e `padding: EdgeInsets.zero`) no lugar de `Column`. Isso evita a exceção fatal do `RenderFlex` vertical caso as fontes do sistema sejam concluídas/ampliadas. Garanta a sincronização entre a altura limite de compactação e a diminuição de paddings verticais.
* **Estruturação de Visão Mensal em PWA/Mobile**: Evite usar layouts do tipo Gantt horizontal ou tabelas com rolagens de múltiplos eixos na visão mensal em ambientes mobile/PWA. Prefira a estrutura de Grid de Calendário Tradicional (7 colunas de Domingo a Sábado) que exibe marcadores/dots de densidade neon nas células e, ao clicar, abre uma gaveta inferior deslizante (`Bottom Sheet`) com a lista cronológica de atendimentos e links rápidos de ação.

---

## 📡 7. Edição e Deploy: VPS vs. Local Frontend (PWA)
* **Confirmação de Escopo**: Antes de iniciar qualquer alteração ou propor comandos, o agente deve ler a memória do projeto em `.agents/memory/MEMORY.md` para identificar o escopo exato (VPS ou local frontend).
* **Alterações no Backend (VPS)**: NUNCA use o script `deploy_vps.sh` ou comandos manuais de `rsync`/`ssh` para modificar arquivos no backend. Use exclusivamente as ferramentas do MCP `fgaos-vps` (como `vps_write_file`, `vps_read_file`) e reinicie o serviço correspondente via `vps_restart_service`.
  - **Diretório Remoto**: Os arquivos do backend na VPS estão localizados em `/root/servidor_tcp/` (e não `/root/fgaos/`). Exemplo: `/root/servidor_tcp/src/routes/barber_routes.js`.
  - **Comportamento de Reinicialização**: O serviço PM2 do backend é nomeado `server` (ID `1`). Ao reiniciar o backend via comando PM2 ou MCP, a conexão HTTP será momentaneamente interrompida causando um erro de `socket hang up`. Aguarde de 5 a 10 segundos antes de realizar novas requisições.
  - **Execução de Migrações Prisma**: Ao executar comandos Prisma na VPS (como `npx prisma db push` ou `npx prisma migrate`), mude obrigatoriamente para o diretório `/root/servidor_tcp/prisma` antes (ex: `cd /root/servidor_tcp/prisma && FITFLOW_DATABASE_URL=... npx prisma db push --schema=...`). Isso garante o uso da instalação local de dependências do Prisma, evitando instalações dinâmicas lentas ou falhas por falta de memória.
* **Alterações no Frontend (PWA/Flutter)**: Edite os arquivos localmente no workspace e, após a compilação local via `flutter build web` (sem a flag obsoleta `--web-renderer`), faça o deploy da pasta `/build/web` correspondente.
* **Atualização de Memória**: Sempre que uma nova regra técnica, correção de bug crítico ou decisão de infraestrutura for estabelecida, ela deve ser integrada à pasta `.agents/memory/` para evitar regressões em futuros chats.

---

## 📡 8. Integração Backend-Frontend & Rotas (FlowOS)
* **Uso Correto de Pools de Banco de Dados**:
  - O backend (`servidor/src`) utiliza múltiplos pools de conexão PostgreSQL. 
  - Use `barberPool` exclusivamente para consultas a tabelas do ecossistema BarberFlow (ex: `organizations`, `members`, `services`, `categories`, `users` locais).
  - Use `pool` apenas para consultas ao banco global (tabelas como `auth_users`, `gt_clients`). A tabela `organizations` NÃO existe no pool global e seu uso causará erros de relação inexistente.

* **Mapeamento de Schema de Banco para API (Snake_case para camelCase)**:
  - Ao retornar registros do backend (ex: `barber_routes.js`), garanta que os campos retornados em snake_case do banco de dados sejam convertidos para camelCase (ex: de `photo_url` para `photoUrl`) para casar exatamente com os modelos de dados e parses no frontend Flutter.

* **Navegação Absoluta e Rotas Aninhadas**:
  - Antes de implementar links de navegação (`context.push` ou `context.go`), sempre confira a definição em `lib/core/router/router.dart`. 
  - Lembre-se de que rotas declaradas dentro de blocos `routes: [...]` de uma rota pai são aninhadas (ex: `services` dentro de `/members` tem o path absoluto `/members/services`).
  - **Regra**: Para rotas de configurações e Meu Perfil, componentes compartilhados (como o Header) devem verificar o `Flavor` ativo da conta: se for `Flavor.flowos`, navegue para `/admin/settings`; se for outro flavor (ex: `Flavor.barber`), navegue para `/settings`. Isso impede que o app acabe em uma rota fora de seu próprio navegador raiz, o que causa falhas de Navigator Key Reservation no Flutter (`!keyReservation.contains(key)`).

* **Dados de Perfil Fallback Global (Backend)**:
  - **Regra**: No backend do BarberFlow (`barber_routes.js`), ao resolver o contexto do usuário logado via `api:getUserContext`, caso a query na tabela de usuários local da barbearia (`users`) retorne nula ou com o campo de nome igual ao e-mail, deve-se consultar a tabela global `auth_users` e usar o campo `username` como fallback antes de recorrer ao e-mail completo do usuário.

* **Prevenção de Colisão de Chaves no Navigator ao fechar diálogos/bottom sheets**:
  - **Regra**: Ao realizar ações de navegação (como `context.push`) a partir de opções dentro de diálogos modais ou bottom sheets logo após fechá-los (`context.pop()` ou `Navigator.pop(context)`), sempre obtenha o `GoRouter` antes do pop e execute a navegação dentro de um `Future.microtask()`. Isso evita transições concorrentes de rotas que disputam a mesma chave de página na árvore de elementos, prevenindo a exceção fatal `!keyReservation.contains(key)`.
  - **Exemplo**:
    ```dart
    onTap: () {
      final router = GoRouter.of(context);
      router.pop();
      Future.microtask(() {
        router.push('/target-route');
      });
    }
    ```

* **Padronização de Alias de Navegação**:
  - **Regra**: Ao definir rotas, utilize nomes de constantes globais em `router.dart` para evitar hardcoding de strings em múltiplos pontos do app, garantindo que qualquer alteração de path seja propagada automaticamente e evite erros de 404 em navegação dinâmica.

* **Prioridade de Casamento de Rotas no GoRouter**:
  - **Regra**: Ao registrar caminhos de rotas no `router.dart`, caminhos estáticos ou mais específicos (ex: `/admin/products/:id/users/new`) devem obrigatoriamente ser declarados **antes** de caminhos que contêm parâmetros dinâmicos na mesma posição (ex: `/admin/products/:id/users/:userId`). Caso contrário, o GoRouter fará o casamento com o padrão parametrizado (ex: interpretando "new" como o parâmetro `:userId`), desviando a navegação de forma incorreta.

* **Restrições de Enum no Banco de Dados para Comandos (`CommandType` / `gt_commands`):**
  - **Regra**: O banco de dados PostgreSQL possui uma restrição de enum estrita na coluna `command_type` da tabela `gt_commands` (valores válidos: `block_engine`, `unblock_engine`, `request_location`, `reset_device`, `set_interval`, `get_info`, `custom`).
  - **Regra**: Ao adicionar novos tipos semânticos de comandos ou atalhos de otimização na interface Flutter (como `interval_eco`, `sleep_on`, `sleep_off`, `static_interval`), o frontend **deve obrigatoriamente mapear e traduzir** estes tipos para os enums compatíveis (`set_interval` ou `custom`) antes de invocar a mutation `gt_commands:send`, evitando que o PostgreSQL rejeite a requisição com erro HTTP 500 de conversão de enum.
  - **Regra**: Os payloads reais dos comandos customizados e otimizações de franquia de dados devem ser enviados associados a estes enums genéricos (`set_interval` / `custom`) e despachados via API de comandos do Traccar.

---

## 🖼️ 9. Robustez Visual e Manipulação de Mídia
* **Imagens em Base64**:
  - Ao carregar fotos dinâmicas vindas da base de dados decodificadas a partir de base64 no Flutter (`Image.memory`), sempre envolva a decodificação (`base64Decode(url.split(',').last)`) em um bloco `try-catch`.
  - Forneça sempre um `errorBuilder` ou um fallback visual seguro (como um ícone padrão estilizado em um container adequado) para evitar crashes visuais em tempo de execução caso a string de dados esteja truncada ou malformada.
* **Fade e Enquadramento de Imagens de Serviço em Cards**:
  - **Regra**: Quando renderizar imagens ilustrativas de serviço no background de cartões de agendamento, posicione a imagem à direita utilizando `FractionallySizedBox(widthFactor: 0.45)` (ou proporção similar) e aplique um `ShaderMask` de gradiente linear para transparência à esquerda. Isso preserva a visibilidade e contraste dos textos localizados na parte esquerda do cartão.

* **Sanitização de Nomes de Perfil baseados em E-mail**:
  - **Regra**: Se o nome retornado pelo banco de dados ou pelos provedores de perfil (`profileDataProvider` / `userContextProvider`) for um endereço de e-mail completo (contendo `@`), o frontend deve limpar a string exibindo apenas a parte local do e-mail (antes do `@`) com a primeira letra em maiúscula (ex: transformando `joao@barberflow.com` em `Joao`). Isso garante que a interface de cabeçalho (headers) e menus de avatar exiba nomes limpos e esteticamente premium, mesmo quando o nome completo do perfil ainda não tiver sido preenchido pelo usuário no banco de dados.

---

## 🧹 10. Higiene do Código e Arquitetura Modular do Servidor
* **Higiene de Arquivos e Scripts Temporários**:
  - **Regra**: Evite deixar arquivos órfãos, patches parciais, scripts antigos de teste ou arquivos de migração provisórios soltos na raiz ou em subdiretórios de produção do ecossistema. Faça uma limpeza periódica de código morto e remova dependências ociosas no `pubspec.yaml` e no `package.json` para manter o repositório limpo.
* **Modulação de Roteamento no Emulador Convex**:
  - **Regra**: O emulador do Convex (`convex_emu.js`) deve ser mantido como um hub de roteamento ultra-limpo, delegando as requisições (`/query`, `/mutation`, `/action`) para submódulos de domínio dedicados na pasta `servidor/src/routes/` (ex: `grill_routes.js`, `barber_routes.js`, `tracker_routes.js`, `billing_routes.js`).
  - **Regra**: Utilize mapeamentos baseados em chaves de objetos (ex: `const queryHandlers = { ... }`) e distribua os manipuladores de requisições de forma modularizada, evitando blocos gigantescos de condicionais `if-else` ou loops aninhados dentro do arquivo central.

---

## 🛡️ 11. Normalização de Redirecionamento HTTP/HTTPS no Dart
* **Prevenção de Perda de Cabeçalhos em Redirecionamentos**:
  - **Regra**: No Flutter/Dart, ao fazer requisições HTTP que sofrem redirecionamento (ex: HTTP -> HTTPS), a biblioteca `http` remove automaticamente o cabeçalho `Authorization` por razões de segurança.
  - **Regra**: Para evitar a perda silenciosa de tokens e falha de autenticação ao conectar com APIs de produção, sempre normalize as URLs no cliente (como no `ConvexClient` ou após recuperar configurações dinâmicas do backend) forçando HTTPS (`https://`) antes de disparar as requisições.

---

## 📱 12. Controle de Ciclo de Vida do Aplicativo e Mapeamento de Flavors (Android/ADB)
* **Identificadores de Pacote (Application IDs)**: Ao rodar comandos ADB ou manipular pacotes nos dispositivos conectados, utilize o mapeamento de IDs de pacote correto correspondente a cada flavor:
  - **SentinelaGPS** (`tracker`): `com.sentinelagps.tracker`
  - **GrillFlow** (`grillflow`): `com.example.flow_os.grillflow`
  - **Agenda OS** (`barberflow`): `com.example.flow_os`
  - **FGA Group Admin** (`admin`): `com.example.flow_os`

* **Comandos Recomendados para Controle e Simulação de Ciclo de Vida**:
  - **Listar Dispositivos Conectados**:
    ```bash
    adb devices
    ```
  - **Forçar Fechamento (Force Stop)**:
    ```bash
    adb -s <device_id> shell am force-stop <application_id>
    ```
  - **Reabertura Limpa via Launcher (Monkey)**:
    Como a estrutura de atividades pode variar ou ser empacotada dinamicamente, prefira sempre o uso do gerenciador `monkey` para disparar a Activity de launcher padrão do pacote de forma robusta:
    ```bash
    adb -s <device_id> shell monkey -p <application_id> -c android.intent.category.LAUNCHER 1
    ```
  - **Simular Reinicialização Rápida (Fechar e Reabrir)**:
    ```bash
    adb -s <device_id> shell am force-stop <application_id> && sleep 2 && adb -s <device_id> shell monkey -p <application_id> -c android.intent.category.LAUNCHER 1
    ```

---

## 🔐 13. Sincronização de Estado de Autenticação Local e SharedPreferences (Flutter/Dart)
* **Sincronização de Flags de Sessão/Segurança**: Toda vez que o aplicativo alterar estados cruciais de segurança ou ciclo de vida do usuário (como a conclusão da troca de senha obrigatória `needs_password_change`), o frontend deve obrigatoriamente persistir essa alteração no armazenamento local (`SharedPreferences`) além do estado em memória (`Riverpod` ou afins).
  - **Regra**: Evite atualizar apenas o estado do provider em memória (`ref.read(...).state = false`). Caso contrário, quando o aplicativo for reiniciado e a sessão restaurada de prefs, o valor desatualizado do armazenamento será recarregado, causando regressão de estados (como redirecionamento incorreto repetitivo para a tela de alteração de senha).

---

## 📦 14. Versionamento de Builds e Códigos de Versão (Play Store / App Store)
* **Prevenção de Rejeição de AAB/APK por Código de Versão Conflitante ou Inferior**:
  - **Regra**: O script `run.sh` define o `versionCode` (build-number) do app dinamicamente baseado no total de commits do Git (`git rev-list --count HEAD`). Mudanças de branch ou builds subsequentes sem novos commits podem resultar em um código de versão menor ou igual ao já enviado para a Play Store, gerando rejeições.
  - **Regra**: Sempre que houver rejeição de build por conflito de versão, o desenvolvedor ou o agente deve:
    1. Criar um novo commit temporário/definitivo para forçar o incremento no contador de commits.
    2. Ou sobrescrever manualmente o valor de `build_number` diretamente no [run.sh](file:///home/dass/Desktop/fgaos/run.sh) para um valor estritamente maior.
    3. Ou rodar a build manual passando o parâmetro explicitamente (ex: `flutter build appbundle --flavor tracker -t lib/main_tracker.dart --build-number=XX`).


---

## 📡 15. Execução de SQL na VPS (PostgreSQL)
* **`psql` não está no PATH do shell da VPS**: O binário `psql` não está acessível diretamente via shell. Para executar queries SQL na VPS, use sempre `docker exec` no container do Postgres:
  - **Regra**: Execute SQL via: `docker exec flowos-postgres psql -U flowos_user -d db_guardian -c "SQL;"`
  - **Regra**: Para comandos via MCP `fgaos-vps`, utilize o endpoint `vps_run_command` com o comando acima encapsulado.
  - **Regra**: Se a máquina local estiver sob rede corporativa que bloqueia a porta 22 (SSH), execute comandos na VPS enviando uma requisição HTTP POST para `https://api.fgaos.com.br/mcp/exec` usando o cabeçalho `Authorization: Bearer <MCP_SECRET_TOKEN>` (obtido do arquivo `.env` local). O JSON do body deve ser `{"tool": "vps_run_command", "arguments": {"command": "<COMANDO_DOCKER>"}}`.
  - Exemplo de UPDATE: `docker exec flowos-postgres psql -U flowos_user -d db_guardian -c "UPDATE ecosystem_configs SET video_url = NULL WHERE ecosystem = 'barber_flow';"`

---

## 🖼️ 16. Troca de Logo de Flavor: Passo Obrigatório de Regeneração de Ícones
* **Regra**: Sempre que a logo de um flavor for alterada (ex: novo arquivo PNG em `assets/logos/<flavor>/`), é obrigatório regenerar os launcher icons nativos Android com:
  ```bash
  dart run flutter_launcher_icons -f flutter_launcher_icons-<flavor>.yaml
  ```
  Isso atualiza os arquivos em `android/app/src/<flavor>/res/mipmap-*/` e `drawable-*/`, garantindo que a splash nativa (exibida antes do Flutter inicializar) também reflita a nova logo.
* **Sem essa etapa**, a splash nativa continuará mostrando a logo antiga mesmo após hot reload/restart.

---

## 📡 17. Sincronização e Conectividade de Rastreadores (Traccar & J16)
* **Sincronização Obrigatória em Tempo Real (Mutations)**: Toda vez que um novo rastreador for criado (`gt_trackers:create`) ou que seu IMEI for atualizado (`gt_trackers:update`), o backend do Convex deve disparar imediatamente e em background o registro do IMEI na API do Traccar usando `registerImeiInTraccar`. Isso previne que o hardware seja rejeitado pelo Traccar com o aviso de `WARN: Unknown device`.
* **Configuração de Servidor via SMS (IP Direto)**: A configuração remota do servidor no rastreador (comando SMS `SERVER`) deve priorizar o uso do IP direto da VPS (`167.172.136.42`) ou subdomínios válidos com registro tipo `A` propagados (ex: `api.fgaos.com.br`). Evite o uso de domínios raiz (ex: `fgaos.com.br`) se eles não possuírem um apontamento tipo `A` ativo no DNS do provedor, pois isso causa falha silenciosa de conexão de dados GPRS no hardware.
* **Limpeza de Cache de Unknown Device**: O Traccar armazena em cache os IMEIs desconhecidos que tentaram se conectar. Se você cadastrar ou atualizar o IMEI na plataforma mas o rastreador continuar sendo rejeitado com `Unknown device` nos logs, execute um reinício forçado no container do Traccar para limpar o cache:
  ```bash
  docker compose restart traccar
  ```

---

## 📡 18. Configuração de Uploads de Mídia e Limites no Servidor (Nginx / Express / PWA)
* **Prevenção de Erros Silenciosos de CORS em Falhas de Upload**: No Flutter Web (PWA), quando o cliente tenta enviar arquivos de mídia (como fotos de perfil ou logotipos) maiores do que o limite do servidor (por padrão `client_max_body_size 1M` no Nginx), o servidor rejeita a requisição imediatamente com o status `413 Request Entity Too Large`.
  - **Regra**: Como as páginas de erro do Nginx por padrão não incluem cabeçalhos de CORS (`Access-Control-Allow-Origin: *`), o navegador bloqueia a resposta. Isso faz com que o Flutter Web capture apenas uma exceção genérica do tipo `ClientException: Failed to fetch`, mascarando o erro real.
  - **Regra**: Em caso de erros de rede genéricos no upload do frontend, teste o endpoint externamente (via `curl` ou Postman) para inspecionar os headers e o código HTTP de retorno bruto.
  - **Regra**: Mantenha o limite do Nginx na VPS configurado em um tamanho confortável (mínimo `15m`) no arquivo `/etc/nginx/sites-available/fgaos-api`.
  - **Regra**: Mantenha uma cópia do arquivo de configuração do Nginx da VPS atualizada em `servidor/nginx/fgaos-api.conf` no repositório para evitar que a configuração de limite de upload seja sobrescrita ou perdida em execuções de setup completo (`--full-setup`).

---

## 📡 19. Regras Específicas do Sentinela GPS (Rastreadores, Filtros e Restrição de Acesso)
* **Ocultação de Equipamentos Pendentes no Mapa e Dashboards**:
  - Rastreadores com `lifecycleStatus != 'instalado'` (como `configurado` ou `estoque`) não devem ser mostrados nas áreas de telemetria e operação ativa do Sentinela GPS (como Mapa, Histórico, envio de Comandos, carrossel de telemetria e notificações de Ignição/FCM).
  - Esses equipamentos devem aparecer apenas na lista geral de Veículos sob a identificação "Aguardando Instalação" (ciano neon). O clique no card desses veículos deve ser interceptado, exibindo um SnackBar informativo e impedindo o redirecionamento ao mapa.

* **Tratamento do Usuário Assis (franciscoassis@gmail.com) no Rastreamento**:
  - O e-mail do arquiteto do projeto (`franciscoassis@gmail.com`) deve ser considerado como cliente normal (não-admin) para efeitos de rastreamento no app cliente, de modo a evitar que ele veja motos de outros usuários em sua conta de testes.
  - No backend (`convex_emu_core.js`), a função `isTrackerAdmin` deve retornar `false` para o e-mail dele.
  - No frontend, o `trackingStreamProvider` deve conter um filtro local para que se o e-mail logado for `franciscoassis@gmail.com`, apenas os veículos associados ao seu e-mail sejam passados no stream.

* **Desenvolvimento sob Restrição de Rede Corporativa**:
  - Em ambientes corporativos onde conexões SSH/SFTP diretas para a VPS possam estar bloqueadas por firewall, o agente deve priorizar implementar soluções de contorno temporárias no frontend local (como filtros em tempo de execução) para permitir testes imediatos do desenvolvedor no emulador, sem deixar de atualizar os arquivos correspondentes na estrutura local do servidor no workspace para deploy subsequente.

* **De-duplicação de Logs no Playback de Rotas**:
  - **Regra**: Para evitar uma experiência de navegação travada ou repetitiva no playback ponto a ponto do mapa, sempre aplique uma filtragem de-duplicadora na lista de posições (`HistoryPoint`). Descarte pontos consecutivos onde a alteração geográfica de latitude/longitude seja menor que **~1.5 metros** (`latDiff < 0.000015` e `lngDiff < 0.000015`), independente da velocidade informada no pacote.

---

## 💻 20. Resiliência Local, Compatibilidade Web e Tipagem Estrita
* **Resiliência a Redes Corporativas (Local Demo Mode)**:
  - **Regra**: Em integrações locais no Next.js (como na pasta `pagina/`) que exijam acesso direto às tabelas do PostgreSQL da VPS via túnel SSH (porta 5432), sempre preveja um tratamento de erro de conexão (`ECONNREFUSED`).
  - **Regra**: O sistema deve chavear automaticamente para um **Local Demo Mode** utilizando dados mockados de alta fidelidade para os profissionais, serviços e assinaturas. Isso permite que a UI e os formulários continuem funcionando sem falhas visuais.
* **Compatibilidade de Animações (Framer Motion)**:
  - **Regra**: Em componentes de cliente Next.js que exijam renderização de animações sofisticadas e transições, utilize sempre a biblioteca `"framer-motion"` importada formalmente (`from "framer-motion"`) em vez do pacote `"motion"`, para evitar falhas de exportação no compilador Turbopack.
* **Tipagem Flexível em Primitivos do Shadcn**:
  - **Regra**: Ao lidar com o seletor de calendário (`Calendar` de `react-day-picker` v9), utilize cast flexível (`as any`) no objeto `classNames` para contornar divergências de chaves internas entre a versão original do Shadcn e a versão atualizada da biblioteca no Next.js, impedindo que o linter barre a build.


