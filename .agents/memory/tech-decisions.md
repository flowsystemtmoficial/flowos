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

## 1.1 Regras Críticas de Faturamento FitFlow (Billing & Communications)
- **Cobrança Pontual no Vencimento**: A data de vencimento (`due_date`) é salva como meia-noite UTC. As queries devem comparar `(p.due_date AT TIME ZONE 'UTC')::date <= hoje::date` sem offsets (+1), garantindo que um vencimento no dia 25 só comece a ser cobrado exatamente no dia 25.
- **Atraso Diário**: `LATE_GRACE_DAYS = 1`. No dia do vencimento (`due_date == hoje`), o status é `pending`. No dia seguinte em diante (`due_date < hoje`), o status passa a ser `late` (atrasado) e a notificação é diária (deduplicação por dia).
- **Blindagem de Cancelados**: Alunos inativos/suspensos ou com `payment_status = 'cancelled_month'` são excluídos de qualquer cobrança via `BILLABLE_MEMBER_AND_PAYMENT_SQL`. Ao cancelar uma mensalidade, cancelam-se todas as faturas anteriores em aberto do aluno e removem-se notificações residuais.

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

## 13. Entradas Financeiras do Mês (Planner Financeiro & Financeiro)
- **Tabela `fin_incomes`**: Criada via `schemaReady` em `servidor/src/routes/financeiro_routes.js` (`id`, `owner_email`, `descricao`, `categoria`, `valor`, `data`, `recebido`, `recorrencia`, `observacoes`).
- **Rotas Convex-emuladas**:
  - `financeiro:listEntradas`: lista entradas do mês com totais (totalMes, totalRecebido, totalPrevisto).
  - `financeiro:createEntrada`, `financeiro:updateEntrada`, `financeiro:removeEntrada`.
- **Integração com Planner Financeiro e Pirâmide da Vida**:
  - `alinhamento:plannerFinanceiro` integra as entradas do mês e calcula `saldoPrevisto` e `saldoRealizado` (entradas − contas).
  - `calcFinancas` prioriza o total das entradas do mês para alimentar `rendaMensal` e o comprometimento percentual da segurança financeira.
  - UI: `PlannerEntradasCard` e `showDialogEntrada` na tela de Planner Financeiro (`/alinhamento/planner-financeiro`).

## 14. Edição e Exclusão de Saídas no Planner Financeiro e Financeiro
- **Backend**:
  - `financeiro:updateSaida`: atualiza todos os campos de `fin_expenses` (`descricao`, `categoria`, `valor_mensal`, `recorrencia`, `data_vencimento`, `parcelado`, etc.), recalculando vencimentos e registrando histórico em `fin_expense_events`.
  - `financeiro:removeSaida`: remove da tabela `fin_expenses` com cascata de pagamentos e eventos.
- **Frontend**:
  - No Planner Financeiro (`zona_alinhamento_screen.dart`): cada item em "Próximos vencimentos" conta com:
    - Botão de **edição direta** (✏️ `Icons.edit_outlined`) que abre `/financeiro/saidas/:id/editar` e atualiza a tela na volta.
    - Botão de **detalhes** (`Icons.open_in_new_rounded`).
    - Botão de **exclusão direta** (🗑️ `Icons.delete_outline_rounded`) com modal de confirmação.
  - Na tela geral de saídas (`saidas_screen.dart`): `_SaidaTile` possui botões de edição rápida (✏️) e exclusão rápida (🗑️) no cabeçalho do card, além do fluxo de edição/exclusão na tela de detalhes (`SaidaDetailScreen`).

## 15. Lançamento de Entradas e Saídas Exclusivamente pelo Tri e Telegram
- **Remoção de Formulários Manuais**: Formulários manuais com inputs tradicionais de cadastro foram substituídos pelo assistente guiado Tri (`assistente_bot.dart`) e pelo bot integrado do Telegram (`telegram_financeiro_webhook.js`).
- **Assistente Tri**:
  - Fluxo `saida`: chat guiado (descrição, valor, categoria, recorrência, parcelamento, vencimento e cartão).
  - Fluxo `entrada`: chat guiado (descrição, valor, categoria, recorrência, recebido/previsto e data).
  - As rotas `/financeiro/saidas/nova` e `/financeiro/entradas/nova` no GoRouter usam `AssistenteRedirectScreen` para abrir o Tri automaticamente.
- **Bot do Telegram (`telegram_financeiro_webhook.js`)**:
  - Saídas: "Mercado 85,90", "Aluguel 1200 #mensal dia 10 #apagar", "Notebook 3600 12x #cartao".

## 16. Responsividade no PC (Full Width), Modal de Edição de Saídas e UI Clean
- **Layout Full Width no PC**: `AlnCentro` em `aln_page_widgets.dart` foi ajustado de `BoxConstraints(maxWidth: 1160)` com `Center` para `Padding(horizontal: 20, child: SizedBox(width: double.infinity, child: child))`, fazendo com que todas as telas do ecossistema preencham todo o espaço horizontal em monitores Desktop/PC.
- **Modal de Edição de Saídas (`showDialogEditarSaida`)**:
  - Implementado em `planner_saida_dialog.dart` espelhando a experiência do `showDialogEntrada`.
  - Integrado no Planner Financeiro (`zona_alinhamento_screen.dart` via `_ItemProximoVencimentoPlanner`) e na tela geral de saídas (`saidas_screen.dart` via `_editar`).
  - Permite editar descrição, valor, vencimento com date picker, chips de categorias, chips de recorrência, parcelamento, cartão e observações, salvando diretamente via `updateSaida` e invalidando os providers de cache.

## 17. Inteligência & Gráficos Estratégicos no Planner Financeiro
- **Suíte de Gráficos (`PlannerGraficosCard`)**: Criado componente em `widgets/planner_graficos_card.dart` integrado ao `PlannerFinanceiroScreen` com 4 visualizações de alta densidade estratégica:
  1. **Fluxo de Caixa & Margem Livre**: `BarChart` comparando Entradas vs. Contas vs. Sobra Livre, com % da taxa de poupança/comprometimento e barra empilhada de alocação de renda.
  2. **Distribuição por Categoria**: `PieChart` Donut Neon com total no centro e badges de categorias com ícones e percentual relativo.
  3. **Curva de Liquidez & Vencimentos**: `LineChart` com a projeção de caixa acumulado do dia 1 ao 31 do mês, destacando dias de entrada e picos de contas a pagar.
  4. **Combustível dos Sonhos & Metas**: Acompanhamento de orçamento planejado vs. investido em cada Plano de Ação e Meta Anual do Triforce.
- **Limpeza e Foco do Planner**: Removidos os cards redundantes de topo (`FinancasCard`, `PlannerEntradasCard`, título e links rápidos), fazendo com que a tela inicie diretamente com o painel de gráficos estratégicos (`PlannerGraficosCard`), consolidando as informações financeiras em uma interface limpa, sem duplicações.

## 18. Card Premium de Contas e Saídas do Mês & Limpeza de Metas Duplicadas
- **Remoção do Card de Dinheiro dos Planos e Metas**: Como as metas e planos já contam com o gráfico visual estratégico "Combustível das Metas & Sonhos" dentro do `PlannerGraficosCard`, o card textual redundante foi completamente removido da `PlannerFinanceiroScreen`.
- **Card Aprimorado de Contas e Saídas (`PlannerContasSaidasCard`)**:
  - Extraído e modularizado em `widgets/planner_contas_saidas_card.dart`.
  - **KPIs em Destaque**: Compromisso Mensal, Total Pago no Mês (verde neon) e Saldo Restante a Pagar (com contador de contas pendentes).
  - **Barra de Quitação do Mês**: Indicador visual dinâmico com percentual de quitação (% quitado), barra de progresso ciano/esmeralda e feedback inteligente sobre o montante que falta para liquidar o mês.
  - **Gastos por Categoria**: Barras proporcionais categorizadas com percentual relativo e cores temáticas harmoniosas.
  - **Próximos Vencimentos Enriquecidos**: Cada conta exibe status contextual dinâmico ("Vence hoje", "Vence amanhã", "Em X dias", "Atrasado há X dias"), valor em destaque, e botões integrados para Edição via modal (`showDialogEditarSaida`), Detalhes e Exclusão imediata.
## 19. Correção de Categorias para Saídas Únicas & Detalhamento de Saídas no Fluxo de Caixa
- **Correção de `monthlyEquivalent` para Saídas Únicas**:
  - Saídas com recorrência `'unica'` estavam retornando `0` em `monthlyEquivalent(row)` em `financeiro_routes.js`, fazendo com que saídas avulsas do mês (como saúde, remédios ou compras pontuais) fossem computadas como `R$ 0,00` em `porCategoriaMap` e não entrassem no `compromissoMensal`.
  - Corrigido no backend para retornar o valor integral da saída única que vence no mês corrente ou está atrasada.
  - Implementada camada de reconstrução resiliente em `PlannerFinanceiro.fromJson` (`zona_hub.dart`) para recalcular o total da categoria a partir das saídas pendentes caso o payload do servidor ainda traga total zerado.
- **Detalhamento de Saídas do Mês no Fluxo de Caixa (`_CardGraficoFluxo`)**:
  - O KPI de contas foi atualizado para **"Saídas do Mês"** com o valor total em destaque e subtítulo detalhado de quitação (`Pago: R$ X · A pagar: R$ Y`), espelhando a clareza e riqueza de informação do KPI de Entradas do Mês.
  - As barras e tooltips do gráfico de fluxo foram unificadas para os termos: **Entradas**, **Saídas** e **Sobra**.
  - No gráfico Donut de Categorias e no card de Contas e Saídas, todas as categorias cadastradas passam a ser renderizadas sem corte ou omissão.

## 20. Modal de Detalhes da Saída e Integração de Saídas ao Triforce (AlnScaffold)
- **Modal de Detalhes da Saída (`PlannerSaidaDetalhesDialog`)**:
  - Criado o componente e função `showDialogDetalhesSaida(context, ref, saidaId: s.id)` em `widgets/planner_saida_detalhes_dialog.dart`.
  - Exibe os detalhes completos de uma saída em formato de modal (Dialog centralizado com cantos arredondados, fundo `kAlnSurface` e borda `kAlnBorder`), sem tirar o usuário do contexto atual.
  - Inclui cabeçalho com categoria, descrição e atalhos de Edição (`showDialogEditarSaida`) e Exclusão imediata.
  - Apresenta card herói com valor da parcela/mensal/total, badge de status, botão direto para registrar/antecipar pagamento (`showPagamentoSheet`), card de parcelamento com progresso, especificações técnicas da conta, botão de boleto anexado, observações, histórico de pagamentos com estorno e timeline de alterações.
- **Unificação da Tela "Gerenciar Saídas e Parcelamentos" (`SaidasScreen`)**:
  - Eliminado o `Scaffold` desacoplado com `FlowCommandCenterHeader` e `FlowBackground`, que fazia a tela parecer "outro app" e escondia a barra lateral do Triforce no Desktop.
  - Integrado o `AlnScaffold(navIndex: AlnBottomNav.financeiro, backgroundColor: kAlnBackground)` com header nativo do Triforce contendo botão de retorno ao Planner Financeiro (`IconButton` com `arrow_back_rounded`).
  - O toque em qualquer saída dentro de `SaidasScreen` agora também aciona diretamente o modal `showDialogDetalhesSaida`.

## 21. Segundo Cérebro: Garimpo de Materiais Épicos & Anatomia do Resumo Perfeito
- **Garimpo de Materiais Épicos (`materiais_epicos_widget.dart`)**:
  - Implementado o framework das 4 fontes essenciais de garimpo intelectual do Segundo Cérebro:
    1. *Indicações de Experts* 👥 (YouTube, Instagram, Jornais, etc.) com atalho para `/cerebro/fontes/nova`.
    2. *Pesquisa de Palavras-Chave* 🔍 ("Melhores livros sobre...") com atalho para `/cerebro/pesquisas/nova`.
    3. *Lista de Referências de Autores* 📋 (Bibliografia e citações de livros) com atalho para `/cerebro/biblioteca`.
    4. *Sugestões da Amazon* 💻 (Algoritmo de recomendação) com atalho para enfileirar em "Quero Ler".
  - Integrado via `MateriaisEpicosCard` e botão `💎` nas AppBars de `pesquisas_screen.dart` e `fontes_screen.dart`.
- **Anatomia do Resumo Perfeito & Anotações Estratégicas (`resumo_perfeito_widget.dart`)**:
  - Escala evolutiva de qualidade:
    - *1. Legalzinho*: Estrutura hierárquica (H1 Conceitos, H2 Anotações, H3 Adicionais) + Código de Cores padronizado (🔴 Vermelho = Mais Valiosos, 🟠 Laranja = Importantes, 🟡 Amarelo = Exemplos ou dados).
    - *2. Ótimo*: Legalzinho + As 6 Perguntas de Ouro das Anotações Estratégicas (Definição, Por que é importante, Como pode ajudar, Quando usar, Quando NÃO usar, Vantagens/Benefícios) + Glossário Mental.
    - *3. Perfeito*: Ótimo + Fixação visual (Imagens, gráficos e mapas mentais 👁️).
  - Tabela `cer_conceitos`: Adicionadas as colunas `quando_nao_usar TEXT` e `beneficios TEXT` no backend (`cerebro_hierarquia_routes.js`) e no frontend (`Conceito` em `hierarquia.dart`).
  - Formulário `_ConceitoForm`: Injetado botão de "Carregar Template Estratégico 📝" (com o exemplo real dos *Hábitos Atômicos*) e atalho para o modal do guia em `hierarquia_screen.dart`, `sementes_screen.dart` e `livro_detail_screen.dart`.

## 22. Maus Hábitos / Anti-Hábitos (Dias Limpos 🛡️) & Corrente Semanal ⛓️
- **Arquitetura & Banco de Dados**:
  - `aln_tasks`: Adicionadas as colunas `mau_habito BOOLEAN NOT NULL DEFAULT FALSE`, `como_evitar TEXT` e `gatilho_recaida TEXT`.
  - `aln_dias`: Adicionada a coluna `notas_maus_habitos TEXT`.
  - Check-ins em `aln_task_checkins` para um anti-hábito representam um **Dia Limpo / Resistido** (vitória sobre o impulso). A ausência de registro na data indica recaída (ou pendente).
- **Registro Diário (`dias_screen.dart` & `alinhamento_dias_routes.js`)**:
  - `alinhamento:getDia` retorna `mausHabitosDia` com status `resistido`, `streakLimpo` (calculado via `sequenciaDias`) e `totalDiasLimpos`.
  - Criada mutation `alinhamento:toggleMauHabitoDia` (`{ habitoId, dia, resistido }`).
  - No `_DiaForm`, criada a seção dedicada `Maus Hábitos / Anti-Hábitos (Dia Limpo)`, permitindo alternar entre "Resisti 🛡️" e "Marcar vitória" com visualização do streak, gatilho, estratégia de defesa e campo de anotações sobre impulsos.
- **Corrente Semanal (`semanas_screen.dart` & `alinhamento_semanas_routes.js`)**:
  - `consolidar(...)` na revisão semanal calcula a `correnteMausHabitos` da semana (Segunda a Domingo).
  - Retorna os 7 elos da semana (`data`, `diaSemana`, `resistido`, `futuro`), `diasLimpos`, `diasPassados`, status `correnteIntacta` e `streakAtual`.
  - No `_SemanaCard` (lista de semanas), adicionado badge com contagem de correntes intactas.
  - No `_DetalheState` (revisão semanal), implementada a seção visual `⛓️ Corrente de Maus Hábitos (Anti-Hábitos)` com os 7 nós conectados por elos dinâmicos (verde para dias limpos, vermelho rompido para recaídas e translúcido para dias futuros).
## 23. Assistente Tri 🤖: Fases 1 & 2 (Rotinas, Context-Aware, Quick Capture NLP e Histórico de Sessão)
- **Fase 1 (Rotinas & Context-Aware)**:
  - Adicionado novo fluxo guiado `antihabito` (`🛡️ Anti-Hábito`): cadastro estruturado de vícios a eliminar com gatilho de recaída, estratégia de defesa e pilar protegido, salvando em `aln_tasks` com `mau_habito = true`.
  - Adicionado novo fluxo guiado `checkin_dia` (`📅 Check-in do Dia`): registro rápido de score de humor, mindset, horas de sono, garrafas de água, treino e dieta com recálculo imediato de energia e saúde.
  - Consciência de Tela (`rotaAtual`): `abrirAssistente` detecta a rota onde o modal foi disparado e prioriza no menu inicial do Tri as opções mais relevantes sob a seção "💡 Sugerido para esta tela" (ex.: finanças destaca saídas/entradas, dias destaca check-in/anti-hábito, tarefas destaca tarefas/planos).
- **Fase 2 (Quick Capture NLP & Histórico de Sessão)**:
  - Parser NLP de Comandos Rápidos (`_analisarComandoRapido`): interpreta comandos de texto livre no input principal sem necessidade de IA externa:
    - Gastos / Saídas: `"gastei 50 almoço"`, `"paguei 35 uber"`, `"saida 120 mercado"` com categorização automática via `_adivinharCategoria` (Alimentação, Transporte, Saúde, Moradia, etc.) e preenchimento de vencimento/recorrência.
    - Entradas: `"recebi 1500 freela"`, `"ganhei 200 pix"`, `"entrada 4000 salario"`.
    - Hidratação e Sono: `"bebi 3 garrafas"`, `"dormi 8 horas"`, `"treinei hoje"`.
    - Vitórias de Dias Limpos: `"resisti doce hoje"`, `"venci o cigarro"`, `"dia limpo refrigerante"`.
    - Tarefas & Hábitos: `"tarefa comprar livro"`, `"habito ler 15 paginas"`, `"meta juntar 10k"`.
  - Persistência de Sessão (`_historicoSessao`): preserva as mensagens anteriores durante a sessão caso o modal seja fechado e reaberto.
  - Botão de Nova Conversa (`_limparHistorico`): ícone de limpeza no cabeçalho permite reiniciar a conversa com o Tri a qualquer momento com um único toque.

## 24. Revisão Semanal 🗓: Grid Visual Bullet/Notion (Hábitos, Anti-Hábitos, Checklist & Review)
- **Visualização Fiel à Imagem de Referência**:
  - Implementado layout de 2 cards (lado a lado em desktop `>= 760px`, empilhados em mobile) com estética minimalista dark `#131A18`, cantos arredondados `16px` e borda `#1E2824`.
  - **Card Esquerdo (Tracker de Hábitos & Anti-Hábitos)**:
    - Topo dinâmico: `💎 Mês DiaInicio ⇒ DiaFim <<` (ex.: `Set 11 ⇒ 17 <<` ou calculado a partir de `periodoTitulo`).
    - Linha de dias: `📅 D · S · T · Q · Q · S · S` em cor dourada/âmbar `Color(0xFFD4A373)` alinhada perfeitamente acima de cada coluna de quadradinho.
    - Hábitos Diários Positivos: Emoji + `:` + 7 quadradinhos de 22x22px (verde `#16A34A` com check branco quando feito, `#1A2320` vazio quando não feito) + observação opcional `| (<22h30)`. Tocar no quadrado alterna o check-in do dia.
    - Faixa divisória vinho: `🚨  EVITE ISSO  👎` (`#451818`).
    - Anti-Hábitos (Maus Hábitos): Emoji + `:` + 7 quadradinhos de 22x22px (vermelho vivo sólido `#DC2626` quando houve falha/recaída, cinza vazio `#1A2320` quando dia limpo/resistido) + título `| Impaciência`, `| Estresse`, `| Criticar`, etc.
  - **Card Direito (Checklist & Review da Semana)**:
    - Topo dinâmico: `💎 Mês DiaInicio ⇒ DiaFim <<`.
    - Seção `CHECKLIST 📝`: Header pill em verde floresta escuro `#0F2B1E` com texto `#86EFAC` + checkboxes quadrados estilizados em azul ciano vívido `#06B6D4` com checkmark branco para tarefas como `Limpar (Dom)`, `Lavar (Sex)`, `Mercado (Sex)`, `Revisão (Sáb)`. Tocar alterna o status.
    - Seção `REVIEW SEMANA 📝`: Header pill em verde floresta escuro + itens com ícones como `💎 7 Aulas RF (Seg - Quin)`, `📢 5 ADS (Seg-Sex)`, `📦 1-4-1`.
    - Botão `+ New`: ação limpa que abre modal para adicionar novo item ao Checklist ou ao Review da Semana.
- **Integração na Revisão de Ciclos (`zona_revisao_screen.dart` & `semanas_revisao_cards.dart`)**:
  - Na tela `/alinhamento/revisao`, no ciclo `2. Planner Semanal`, implementado o carrossel horizontal de semanas com setas `<` e `>` e scroll suave (igual ao carrossel de dias `DiasRevisaoCards`).
  - Cada semana no carrossel renderiza o par de cards estilizados (Card 1: Tracker Semanal com caixinhas interativas; Card 2: Checklist & Review), sincronizando check-ins e tarefas via Riverpod em tempo real.
## 25. Editor de Mapas Mentais (Triforce): Quadros com Tema, Floating Toolbar, Splice de Exclusão e Anti-Corte
- **Quadros Delimitadores com Tema no Topo (Seções/Frames)**:
  - Permite agrupar múltiplos nós selecionados em uma caixa delimitadora translúcida com cabeçalho escuro (`#141720`) no topo contendo o título da seção/tema (ex: `"Conversão Inteligente"`, `"Pós-venda & Ativação"`), ícone e botões de editar/excluir.
  - O corpo do quadro usa `IgnorePointer`, permitindo interagir, arrastar e clicar nos nós internos livremente sem bloquear a manipulação no canvas.
- **Prevenção de Nós Cortados (Anti-Corte)**:
  - A altura dos nós agora utiliza `constraints: BoxConstraints(minHeight: boxHeight)` em vez de `height` rígido, e `clipBehavior` anti-alias restrito foi removido do texto (mantido apenas em cartões com imagem).
  - Largura adaptável entre 160 e 220px com base no tamanho do texto, `height: 1.3` fixo na fonte `GoogleFonts.inter`, e padding horizontal de 28px e vertical de 32px garantem que descendentes e palavras longas nunca sejam cortadas.
- **Exclusão de Nó com Emenda Automática (Splice)**:
  - Ao excluir um nó intermediário (`_deleteNode`), o nó pai anterior é identificado e todas as arestas dos nós filhos são reconectadas diretamente ao pai (`Pai -> Filho`), preservando os rótulos de conexão e mantendo a árvore estruturada sem apagar os descendentes.
- **Popup Flutuante no Nó Selecionado (Floating Toolbar)**:
  - Ao selecionar um nó, uma barra de ferramentas escura (`#13161F`) com borda neon e sombra suave flutua logo acima do nó.
  - Oferece: seleção de 5 cores rápidas da paleta com 1 toque, botão de alternar Negrito (`B`), botões de aumentar (`+`) e diminuir (`-`) tamanho em escala de 10% com indicador percentual, botão de criar Quadro com Tema (`Icons.crop_square_rounded`), edição rápida de texto e exclusão com emenda automática.
## 26. Mapas Mentais (Triforce): Drag Independente, Centralização Perfeita, Subárvores Soltas, Cards com Pastas e Chatbot TRI Centralizador
- **Arrasto Independente de Nós (Prevenção de Mover Outro Nó)**:
  - Adicionado `key: ValueKey('node-$id')` ao `Positioned` de cada nó em `_buildNode`, garantindo que o Flutter mantenha a identidade dos ponteiros e elementos entre reconstruções.
  - Limpeza de `_groupSelection` em `onPanStart` e `onTap` caso o nó selecionado não pertença à seleção múltipla atual, evitando que arrastos subsequentes movimentem nós selecionados anteriormente.
  - `onPanUpdate` agora resolve o nó explicitamente via `_nodeById(id)`.
- **Centralização Perfeita de Texto no Meio do Nó**:
  - Container de texto configurado com `alignment: Alignment.center` e `constraints: BoxConstraints(minHeight: textAreaMinHeight)`, garantindo que textos de uma ou múltiplas linhas fiquem perfeitamente centralizados vertical e horizontalmente no centro geométrico do nó.
- **Filhos de Nós Soltos (Fim do Recuo para Trás / (0,0))**:
  - `_addChildNode` e `_insertStrategicNode` agora calculam as coordenadas iniciais a partir de `basisNode` (`basisX + _kLevelSpacing`, `basisY + offset`), evitando inicializações incorretas em `(0, 0)`.
  - `_relayoutTree()` foi refatorado para identificar todas as raízes presentes no mapa (`isRoot == true` + qualquer raiz de componente desconexo sem pai). Subárvores soltas são organizadas preservando o `(x, y)` de sua própria raiz, permitindo que seus filhos se ramifiquem ordenadamente para a direita sem recuar para trás.
- **Formato de Cards Modernos e Gestão de Pastas**:
  - `FlowOSMindMapsScreen` migrada de lista linear esticada para `SliverGrid` responsivo (`195px` de altura, 1 a 3 colunas) com cards escuros translúcidos (`#141824`), mini cover visual dos nós, tag da pasta, contagem de nós e data de atualização.
  - Barra superior de abas/chips com filtro por pastas (`📁 Todas (N)`, `📁 Vendas`, `📁 Infraestrutura`, etc.) e modal para criar nova pasta e mover mapas mentalmente via `aln_mind_maps:update`.
- **Chatbot TRI como Centralizador Exclusivo de Criação**:
  - Removidos botões obsoletos da AppBar ("Trazer do FGA OS" e "Importar JSON").
  - `AssistenteFab` integrado como FAB da tela de mapas mentais.
  - Implementado o fluxo guiado `mapa_mental` no TRI (`fluxo_mapa_mental.dart`), permitindo criar mapas com Tópico Central, Metodologia (TED, HTC ou Livre) e Pasta selecionada diretamente pela conversa inteligente com o assistente TRI.

## 27. Mapas Mentais (Triforce): Conexões Laterais de Arestas e Painéis de Bullets sem Sobreposição
- **Conexões de Arestas Estritamente Laterais (Sem Entrar por Cima/Baixo)**:
  - Em `_MindMapEdgePainter` e `_calcEdgeMidPoint`, substituído o cálculo de interseção radial `_borderPoint(rect, target)` por âncoras horizontais estritas.
  - Quando o filho está à direita do pai (`toRect.center.dx >= fromRect.center.dx`), a curva cúbica bezier parte do centro da lateral direita do pai `(fromRect.right, fromRect.center.dy)` e chega ao centro da lateral esquerda do filho `(toRect.left, toRect.center.dy)`.
  - Se o filho estiver à esquerda, a âncora inverte correspondentemente. Isso elimina curvas que entravam pelo topo (`top`) ou pela base dos nós em ângulos inclinados, garantindo a estética fluida clássica de mapas mentais horizontais (estilo XMind/MindNode).
- **Prevenção de Bullets Ocultos ou Sobrepostos por Nós Vizinhos**:
  - `_bulletsPanelHeight` ajustado com `copyWith(height: 1.3)` no cálculo de altura de texto, margens verticais reais por linha (4px) e folga de segurança para nunca subestimar o tamanho visual renderizado.
  - O algoritmo de árvore `_relayoutTree()` agora rastreia a coordenada inferior ocupada em cada profundidade (`depthBottoms[depth] = y + below`). Se um nó interno ou folha tiver topo `y - above` que colida com o fundo do nó anterior na mesma coluna, ele e todos os filhos de sua subárvore são empurrados para baixo (`minY = prevBottom + _kLeafGap + above`).
  - Cursores globais de layout avançam considerando a base total do nó pai com bullets `math.max(cursorY, y + below + _kLeafGap)`.
  - O diálogo de edição do nó (`_editNodeText`) agora chama `_relayoutTree()` incondicionalmente ao salvar, assegurando que adicionar, editar ou remover bullets reorganize a árvore instantaneamente, empurrando nós abaixo e evitando sobreposições.
## 28. Mapas Mentais (Triforce): Desenhos e Sketches para Conceitos Visuais (Sketchwow & The Gap and The Gain)
- **Conceito & Filosofia**:
  - *"Desenhos são ferramentas eficazes quando queremos deixar um **conceito** mais visual. Só iremos usar esse tipo de mapa mental para conceitos e facilitar sua aplicação e compreensão."*
  - Recomendações e inspiração em ferramentas como **Sketchwow** (sketches manuais expressivos), **Flaticon** no **Xmind** ou **Whimsical**.
- **Templates de Sketches Implementados (`mapa_mental_estrategico_card.dart`)**:
  - **1. Ciclo Exponencial de Ganhos (`gerarTemplateSketchCicloGanhos`)**:
    - Loop cíclico de retroalimentação horária com 4 etapas em pílulas de marca-texto amarelo (`#FACC15`):
      1. *COMEÇA A PENSAR EM GANHOS* (Topo, y: -240)
      2. *ENXERGA CADA VEZ MAIS GANHOS* (Direita, x: 340)
      3. *CRIA CADA VEZ MAIS GANHOS* (Base, y: 240)
      4. *MAIS FELIZ E LIVRE SERÁ* (Esquerda, x: -340)
    - Conectores com rótulos de transição: "Expansão da Percepção", "Ação & Criação", "Conquista & Liberdade", "Retroalimentação".
    - Nó central com ícone e gráfico ascendente, `@GURISONHADOR` e fundo `sketch_dots`.
  - **2. A Lacuna - The Gap and The Gain (`gerarTemplateSketchLacuna`)**:
    - Eixo vertical de progresso em pílulas ovais rosa claro (`#FDA4AF`):
      - *INÍCIO* (Ponto de Partida) ➜ *CONQUISTADO* (Progresso Real) ➜ *IDEAL* (Futuro Inatingível).
      - Conexão *Início ➜ Conquistado* rotulada com "Mensura Progresso (O Ganho)".
      - Conexão *Conquistado ➜ Ideal* rotulada com "A Lacuna (Gera Ilusão)".
      - Conexão tracejada *Início ➜ Ideal* rotulada com "Visualiza".
    - 5 Dores da Lacuna com marca-texto rosa/vermelho (`#F43F5E`):
      - *FOCO NA FALHA*, *FRUSTRAÇÃO*, *AUTOCOBRANÇA*, *DESMOTIVAÇÃO*, *BAIXA AUTO-ESTIMA*.
    - Nó *Mundo Externo* (Expectativas alheias) e *Seu Mindset* (Foco no Ganho Real).
- **Editor & Canvas (`flowos_mindmap_editor_screen.dart`)**:
  - **Fundo Caderno Sketch (`sketch_dots`)**: Implementado `_SketchDotGridPainter` sobre `#FEFCE8`, desenhando grade de pontos âmbar a cada 28px fiel ao caderno de anotações do Sketchwow.
  - **Contraste Inteligente**: Nós com fundo claro (`computeLuminance() > 0.45`, como amarelo ou rosa) utilizam automaticamente texto escuro `#0F172A` em vez de branco, garantindo contraste perfeito.
  - **Traço de Caneta nas Arestas**: Quando `_isLightBackground` for verdadeiro, arestas, rótulos e setas são desenhados em tom escuro `#1E293B` (estilo caneta nanquim), com labels em caixas brancas nítidas.
  - **Inserção Rápida de Nós**: Adicionados os tipos `sketch_pill` (pílula amarela marca-texto) e `sketch_pain` (tag de dor da lacuna rosa).
- **Chatbot TRI & Cards (`fluxo_mapa_mental.dart` & `flowos_mindmaps_screen.dart`)**:
  - Opções `sketch_ciclo` e `sketch_lacuna` integradas ao seletor de metodologia do TRI.
  - Cards e AppBar permitem instanciar os sketches com um toque.

## 29. Mapas Mentais (Triforce): Fluxogramas com Memória Associativa, Formas Geométricas, Flechas Direcionais e Legenda
- **Conceito & Características Únicas**:
  - *Interconexões sequenciais*: ramos e linhas possuem flechas indicando a direção (➔) que o fluxo segue.
  - *Formas geométricas simbólicas*:
    - **Cilindro (🛢️ / `cylinder`)**: Bancos de dados e repositórios de dados. Renderizado com `_CylinderPainter` customizado (elipse superior, corpo 3D com degradê e elipse de base).
    - **Círculos (⭕ / `circle`)**: Camadas de organização da informação, conjuntos ou grupos. `BorderRadius.circular(999)`.
    - **Retângulos (▭ / `rectangle`)**: Etapas do processo. `BorderRadius.circular(3)`.
    - **Retângulo Arredondado (▢ / `rounded`)**: Sub-etapas do processo. `BorderRadius.circular(22)`.
    - **Triângulos / Pirâmides (🔺 / `triangle`)**: Pirâmides ou tríades hierárquicas. Renderizado com `_TrianglePainter` trapezoidal/triangular de pirâmide.
    - **Quadrados (🟧 / `square`)**: Quadrantes, checklists ou matrizes de informação. `BorderRadius.circular(4)`.
  - *Legenda de Processo*:
    - Card flutuante expansível/recolhível sobre o canvas (`_buildFlowchartLegendCard`) detalhando o significado visual de cada símbolo geométrico e atalhos de memória associativa.
    - Alternância via botão no canvas ou na AppBar (em telas >= 600px).
- **Templates de Fluxogramas Implementados (`mapa_mental_estrategico_card.dart`)**:
  - **1. Fluxograma PCLR (`gerarTemplateFluxogramaPCLR`)**:
    - Fluxograma com banco de dados em cilindro (`cylinder`), camadas organizacionais circulares (`circle`), etapas 1, 2 e 3 em retângulos (`rectangle`), sub-etapas em retângulos arredondados (`rounded`), checklist em quadrado (`square`), e conexões sequenciais com flechas direcionais (`arrow: true`).
  - **2. Hierarquia e Tríade do Aprendizado (`gerarTemplateTriadeAprendizado`)**:
    - Pirâmide de 3 níveis em triângulo (`triangle`): Nível 1 - Conhecimento Passivo, Nível 2 - Prática Deliberada, Nível 3 - Maestria & Ensino.
    - Camada de sustentação circular e matriz de aplicação em quadrado, com flechas direcionais interconectadas.
- **Editor & Toolbar Flutuante (`flowos_mindmap_editor_screen.dart`)**:
  - A toolbar flutuante do nó selecionado (`_buildSelectedNodeFloatingToolbar`) inclui o botão "Forma geométrica" (`Icons.category_outlined`), permitindo ao usuário alterar o nó selecionado em tempo de execução para qualquer uma das 6 formas geométricas (Padrão, Retângulo, Arredondado, Quadrado, Círculo, Cilindro ou Triângulo).
  - O diálogo de edição de arestas (`_editEdgeLabel`) agora possui switch interativo para ligar/desligar a flecha direcional na aresta (`arrow: true`).
  - `_MindMapEdgePainter` desenha cabeças de flechas rotacionadas no ângulo exato da tangente de chegada em `toRect`.
- **Chatbot TRI & Guias (`fluxo_mapa_mental.dart`, `mapa_mental_estrategico_card.dart`, `flowos_mindmaps_screen.dart`)**:
  - Seletor do assistente TRI com as opções `fluxograma_pclr` e `fluxograma_triade`.
  - Guia visual "Fluxogramas" com tabela de memória associativa completa e atalhos rápidos de inserção de nós e templates.

## 30. Mapas Mentais (Triforce): Brainstorming / Ideação Divergente & Convergente e Máquina de Primeiros Clientes
- **Metodologia dos 7 Passos para Ideação & Validação**:
  1. *Defina a Ideia / Problema / Solução Central*: Desafio nuclear ou objetivo no centro do mapa mental (`#FACC15`).
  2. *Gere Inúmeras Ideias e Oportunidades (Pensamento Divergente)*: Expansão ampla de hipóteses, formatos, canais e ofertas sem autocrítica (`#38BDF8`).
  3. *Faça um Ranking das Oportunidades (Pensamento Convergente)*: Priorização das hipóteses da 1ª mais promissora para a menos promissora (`#A855F7`).
  4. *Teste a 1ª Ideia e Anote os Resultados ✍🏻*: Execução prática e registro de métricas nos nós e bullets (`#FB7185`).
  5. *Teste a 2ª Ideia e Anote os Resultados ✍🏻*: Validação de tração de mercado.
  6. *Repita para as Melhores Ideias ✍🏻*: Ciclo iterativo de refinamento contínuo.
  7. *Analise os Resultados e Conclusão Lógica do Padrão ✅*: Consolidação das **6 Perguntas de Ouro**:
     - *1. O que deu mais certo?* (Maior retorno com menor esforço)
     - *2. O que pode ser melhorado da próxima vez?* (Ajustes de copy, canal, oferta)
     - *3. O que deu errado?* (Gargalos de conversão)
     - *4. Por que deu errado?* (Causa-raiz identificada)
     - *5. O que eu aprendi com isso?* (Princípio definitivo consolidado)
     - *6. Novas oportunidades antes invisíveis?* (Insights emergentes da execução)
- **Templates Implementados (`mapa_mental_estrategico_card.dart`)**:
  - `gerarTemplateBrainstormingIdeacao`: Estrutura com nó central, 4 hipóteses divergentes, 3 rankings convergentes, testes práticos com bullets de métricas e os 6 bullets da conclusão lógica.
  - `gerarTemplateMaquinaPrimeirosClientes`: Funil sequencial (1. A máquina ➔ 2. Lista ➔ 3. Abordagem ➔ 4. Resposta ➔ 5. Conversa ➔ 6. Reunião ➔ 7. Proposta), metas de volume (200 telefones / 200 emails / 10 dias) e segmentação de nicho (Clínicas Odontológicas).
- **Editor & Canvas (`flowos_mindmap_editor_screen.dart`)**:
  - Atalhos de inserção de nós no switch: `brainstorm_central`, `brainstorm_divergent`, `brainstorm_ranking`, `brainstorm_test`, `brainstorm_conclusion`.
  - Conexão nos callbacks `onCriarTemplateBrainstorming` e `onCriarTemplateMaquinaClientes` do guia estratégico.
- **Chatbot TRI (`fluxo_mapa_mental.dart`) & Lista de Mapas (`flowos_mindmaps_screen.dart`)**:
  - Opções `brainstorming_ideacao` e `maquina_clientes` integradas ao assistente TRI e à barra superior/card da tela de mapas mentais.





## Ditado em mapas mentais (2026-10-17)
- Componente reutilizável core/speech (driver + sessão) e DictationButton usa speech_to_text 7.5.0. Sem Gemini/VPS/gravação persistida; reconhecimento do SO/navegador pode processar online. Só inicia ao toque; fallback permite digitar se indisponível.
- Integração: texto do nó, bullets, rótulo de conexão, quadros/temas, renomear mapa e título na criação via TRI. pt-BR; resultados cumulativos substituem a fala da sessão preservando o texto na posição do cursor (não apaga seleção).
- Uma sessão compartilhada por app; cancela ao editar manualmente, remover/fechar campo ou pausar/ocultar app. Geração ignora callbacks atrasados inclusive permissão pendente. Serviço aguarda done (não notListening) e até 2s de resultado final ao parar; sem reinício automático.
- Android RECORD_AUDIO + RecognitionService no manifest, Bluetooth desabilitado no driver. iOS exige NSMicrophoneUsageDescription e NSSpeechRecognitionUsageDescription. Nativos além Android/iOS não iniciam plugin nesta entrega. Web depende de navegador/HTTPS. Reiniciar/buildar app após adicionar plugin; iOS real precisa validação em ambiente Apple.
- Sete testes sintéticos de preservação, parciais, exclusividade, erros, cancelamento e ciclo de vida. Guia docs/produtos/triforce/mindmap-dictation.md. Não alegar teste de áudio em celular físico sem fazê-lo.


- Complemento do ditado: nove testes passaram, incluindo dois do driver para notListening sem done e cancelamento do timer entre sessões. A API moderna usa SpeechListenOptions (sem parâmetros legados). Primeiras compilações web e APK Android debug passaram; compilação final inclui a espera de término com fallback de 2s. iOS físico permanece sem validação neste Windows.

## Mapas mentais: workspace operacional (2026-10-17)
- O editor Triforce passou a manter rascunho local, revisão otimista e histórico de até 50 versões; alterações concorrentes exigem reabrir para revisar.
- A visualização Lista permite ditado, edição, reparenting e reordenação. Mover um ramo troca apenas a aresta do pai; os descendentes permanecem ligados. Copiar duplica nós e arestas com novos IDs.
- Tópicos podem ser vinculados a infraestrutura e virar oportunidades no Business; Mentor recebe apenas o ramo selecionado e requer revisão humana antes de inserir sugestões.

## Ofertas e planos do Triforce Business (2026-10-17)
- Planos de uma oferta são entidades relacionais em `aln_business_offer_plans`, com modelo DIY/DWY/DFY, headline, bullets, implantação e mensalidade; o JSONB legado da oferta permanece como compatibilidade.
- A listagem do Business hidrata os planos relacionais por oferta e mantém fallback para registros antigos. A interface oferece visualização completa e edição separadas.
- O editor de oferta usa cartões de planos com botão de adicionar/remover e campos estruturados; o envio continua sincronizando as entidades filhas no backend.
- Isolamento de Comunicação do Triforce vs FitFlow: `triforceAdapter` é completamente desacoplado de `fitflowAdapter`. Canais do Triforce com `ai_enabled = false` operam estritamente como chat humano (sem robô, sem mensagens de Lia, sem cardápio de CT/Johntopteam e sem encerramento ou handoff automático). Crons de alunos, planos, cobranças e relatórios diários de CT em `scheduler.js` executam exclusivamente se `channel.app === 'fitflow'`. Conversas criadas no Triforce iniciam com `mode = 'human'`.
