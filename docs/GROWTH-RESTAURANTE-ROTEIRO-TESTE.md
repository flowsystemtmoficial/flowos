# Growth Restaurante: roteiro de verificação

Objetivo: confirmar no app real que o workspace **Growth Restaurante** funciona e que o **ImobGrowth não mudou**.
Nada disso foi aberto no app ainda; só `flutter analyze` e testes automatizados rodaram.

## 0. Antes de começar (segurança)

- **Não use o banco da VPS.** Abrir qualquer tela do workspace cria registros (infra + mercado) para o dono logado.
- Use um PostgreSQL local isolado: em `servidor/`, `cp .env.example .env` e aponte `DATABASE_URL` para um banco local vazio (não copie valores do `.env` de produção).
- Suba a API: `cd servidor; npm ci; npm run dev` (porta 4000, confira `/health`).
- Para que o primeiro acesso adote o mercado "Alimentação e agronegócio", crie antes, no banco local, um mercado com esse nome e o nicho "Restaurantes e bares" (ou crie pela tela de Mercados). O teste da seção 2 cobre os dois casos.
- Suba o app apontando para a API local: `cd frontend; flutter run -t lib/main_alinhamento.dart` (ou `main_admin.dart`).

## 1. Testes automatizados (rápido)

```powershell
cd servidor; npm test
cd ../frontend; flutter test test/imob_niche_io_test.dart test/infra_workspace_host_test.dart test/imob_market_map_test.dart test/imob_niche_map_test.dart
```

Esperado: tudo verde (servidor 140/140; Flutter 20/20 nesses arquivos).
Obs.: a suíte completa do Flutter tinha 6 falhas em Mentor (overflow em `mentor_screen.dart:415`), de arquivo não tocado; não foi reexecutada após as últimas mudanças.

## 2. Workspace (primeiro acesso)

Menu: Triforce › Operação › Infraestruturas de IA › **Growth Restaurante**.

| # | Passo | Esperado |
|---|---|---|
| 2.1 | Abrir **Mercado** | Abre sem erro; cria a infra "Growth Restaurante" e o mercado "Alimentação e agronegócio" |
| 2.2 | Sem mercado prévio: repetir 2.1 | Cria o mercado do zero com os textos preliminares |
| 2.3 | Com mercado prévio (criado antes): abrir Mercado | **Adota** o existente, sem duplicar, sem apagar detalhes nem nichos |
| 2.4 | Recarregar a página e abrir de novo | Idempotente: nenhum registro novo (conferir em Negócio › Infraestruturas e Mercados) |
| 2.5 | Abrir ImobGrowth > Mercado | Continua igual; infra e mercado do ImobGrowth intactos |

## 3. Telas, uma a uma (Growth Restaurante)

Em cada tela confira: título "Growth Restaurante · …", cor laranja, **nenhum** texto de corretor/imóvel/COFECI/CorretorLink.

| Tela | Verificar |
|---|---|
| Mercado | Título e dica falam de restaurante. "Prompt" gera texto de alimentação e agronegócio. Importar/salvar funciona |
| Nichos | "Restaurantes e bares" aparece em FOCO; criar nicho abre diálogo com dica "Ex.: Pizzarias com delivery" |
| Nicho (foco/editar) | Links internos permanecem em `/growth-restaurante/...`, nunca `/imobgrowth/...` |
| Dores | Prompt fala de restaurante; salvar e recarregar mantém |
| Persona | Idem |
| Marca | **Sem** bloco "Identidade visual" (sem ecossistema de app) |
| Mecanismo / Oferta | Prompt sem texto imobiliário |
| Precificação | "Quanto o dono de restaurante paga"; capítulos 1 a 5; **sem** capítulo 6 "Planos do site"; dica da métrica: "pedidos feitos pelo WhatsApp…" |
| Infraestrutura (5 camadas) | Título "Growth Restaurante · Dados" etc.; **sem** base de imóveis, memória, integração app→site, nem botão de sugestões; adicionar item/módulo funciona |
| Clientes (GrillFlow) | Lista os restaurantes (orgs GrillFlow do banco local) com plano, pagamento (Em dia/Teste/Atrasado/Expirado), vendas 30 dias e última venda. Só o admin da plataforma enxerga; outro usuário vê a mensagem de acesso restrito. MRR soma só "Em dia" |
| Jarvis | Raio-X cita restaurantes, MRR e quem está sem vender (vem de `operacaoProduto`, não inventa números) |
| Banco de Módulos | Abre a tela global (os módulos são compartilhados com o ImobGrowth: esperado) |
| Relatórios | Só a infra do restaurante; MRR, "Atrasados" e vendas dos clientes vêm dos restaurantes GrillFlow, **nunca dos clientes do ImobGrowth** |
| Tarefas | Título "Growth Restaurante"; aparece tarefa com tag `#growthrestaurante` ou em plano com "growth restaurante" no título |
| Financeiro | Lançar custo de teste; aparece só neste produto; não aparece em ImobGrowth |

Conferir o prompt de cada tela copiando o texto e procurando: `imobili`, `corretor`, `imóve`, `COFECI`. Esperado: nenhuma ocorrência.

## 4. Regressão do ImobGrowth

Abrir cada item do menu ImobGrowth (Mercado, Nichos, Dores, Persona, Marca, Oferta, Infraestrutura, Precificação, Relatórios, Tarefas, Financeiro) e conferir:

- Textos e prompts iguais aos de antes (vocabulário imobiliário, CorretorLink na Marca).
- Precificação ainda mostra "Planos do site"; Infraestrutura mostra base de imóveis e integração app→site.
- Relatórios mantém MRR real dos clientes.

## 5. Isolamento entre infras

- Salvar uma dor no restaurante: **não** aparece no ImobGrowth, e vice-versa.
- Lançar um custo no Financeiro do restaurante: não soma no ImobGrowth.
- Menu: nenhum id duplicado, destaque do item ativo correto ao navegar.

## 6. Limites conhecidos (não são bugs)

- Textos e valores do restaurante são **hipóteses a validar**: `kRestauranteSector` (`frontend/lib/features/alinhamento/data/infra_sector.dart`), faixa de setup "R$ 2 mil a R$ 15 mil", exemplos 600 pedidos/mês e R$ 15 de margem, valores iniciais do configurador (herdados do ImobGrowth) e o seed em `servidor/src/business/system-workspace.js`.
- Sem app próprio: Versões, Logs de Erros e Sites ficam fora do menu.
- Cor interna das telas de nicho ainda é o azul do ImobGrowth em alguns pontos.
- Banco de Módulos é global.
- MRR do restaurante = soma do plano (`grill_plans.js`, hoje R$ 70 Básico) dos donos com fatura `grillflow:*` paga e acesso válido. Trial e expirados ficam fora. Regra a validar com o primeiro cliente real.
- A tela Clientes é só leitura: criar/remover restaurante continua no FGA Admin.
- `grill:createOrganization/removeOrganization/createUser/listOrganizations` agora exigem admin da plataforma (`admin` ou `flowos_admin`). O FGA Admin precisa estar logado com esse papel.

## 7. Antes de publicar

- Nada foi commitado. Revise `git status` e faça commit só do que pertence a esta entrega.
- Mudança em `servidor/src/business` e rotas: opcional rodar `/code-review` antes do push (não toca billing/auth).
- Deploy da API é por push em `main` (`deploy-server.yml`); o rollback não reverte dados criados pelo `ensureWorkspace`.
