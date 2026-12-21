# Como criar uma nova Infraestrutura de IA (Triforce)

Exemplo existente: **Growth Restaurante** (`growth-restaurante`). O ImobGrowth é a infra legada, com rotas e menu escritos à mão e telas extras (Extração Maps, KPIs, Clientes, Suporte, Playbook, Versões, Logs, Sites).

Esta receita cobre a **gestão no Triforce** (Mercado, Nichos, Dores, Persona, Marca, Oferta, Infraestrutura, Banco de Módulos, Precificação, Relatórios, Tarefas, Financeiro). App próprio (flavor, backend, CI) é outra entrega.

## Passos (3 arquivos + 1 conferência)

### 1. Servidor: registrar o workspace
`servidor/src/business/system-workspace.js`
- Criar `<NOME>_KEY`, o seed da infra (`infraSeed`: nome, mercado, nicho, textos preliminares), `marketName` e `sectorStats`.
- Adicionar a entrada em `SYSTEM_WORKSPACES` (`key`, `infraSeed`, `marketName`, `sectorStats`, `legacyInfraLike`).
- `system_key` é VARCHAR(40), minúsculas, números e hífen.
- Teste: duplicar o caso do Growth Restaurante em `servidor/tests/system-workspace.test.js` (coexistência, idempotência, adoção do mercado existente).
- A chave é **adotada por nome**: se já existe um mercado/infra com o nome do seed, ele é vinculado sem duplicar.

### 2. Frontend: o vocabulário do setor
`frontend/lib/features/alinhamento/data/infra_sector.dart`
- Criar uma constante `kXxxSector` (`InfraSector`). São os termos que entram nos prompts de IA: cliente, concorrentes, regulação, faixa de setup, exemplos numéricos etc.
- Os textos são hipóteses até serem validados: revise antes de usar os prompts.

### 3. Frontend: a config da infra
`frontend/lib/features/alinhamento/presentation/infra_workspace_config.dart`
- Criar `static const xxx = InfraWorkspaceConfig(key, label, accent, nicheHint, sector, icon, screens: kInfraScreensWithoutApp)` e incluir em `all`.
- Isto gera **sozinho**: rotas (`routes_alinhamento.dart` › `buildInfraWorkspaceRoutes`), árvore do Triforce (`nav_node.dart` › `_infraNode`) e menu lateral (`aln_page_widgets.dart` › `_generatedInfraRail`).
- Quando houver app: `hasApp: true` (blocos da base viva e integração app→site), `hasSitePlans: true` (capítulo "Planos do site"), `brandEcosystem`/`brandAppLabel` (Marca mostra a identidade visual).
- Para ter menos telas, liste só as desejadas em `screens` (Mercado é obrigatório: o workspace nasce nele).

### 4. Conferir
```powershell
cd frontend; flutter test test/infra_catalog_test.dart
cd ../servidor; npm test
```
`infra_catalog_test.dart` percorre **todas** as infras de `InfraWorkspaceConfig.all` e falha se: a chave não está no servidor, falta rota para uma tela, o menu aponta para rota inexistente, há id de menu duplicado, ou algum prompt traz vocabulário de outro setor (imobiliário/corretor/COFECI).

## O que ainda é manual (fora da config)

| Onde | O quê |
|---|---|
| `triforce_platform_costs_screen.dart` (`kCustoSaasOpcoes`) | Incluir `('<key>', '<Label>')` para o nome aparecer no seletor do Financeiro |
| `core/config/dynamic_config_service.dart` e `triforce_brand_studio_screen.dart` (`_AppBrandTarget`) | Só se a config tiver `brandEcosystem`: registrar o ecossistema para ter logo e renomear a infra na tela Marca |
| `servidor/src/business/bu-odisseia.js` (`BU_PRODUCTS`) | Só se a infra tiver `odisseiaProducts`: repetir os mesmos produtos, senão o servidor recusa |
| `assistente_bot.dart` (`_montarFluxos`) | Fluxo "tarefa" do Tri específico da infra, hoje fixo em ImobGrowth e ChefGrowth (opcional) |
| `triforce_search_dialog.dart` | Entradas da busca global (opcional) |
| Tarefas | Funcionam por palavra no título do plano (`label` em minúsculas, ou a `key`) ou pela tag `#<key sem hífen>` |
| Jarvis da infra | Automático: `InfraScreen.jarvis` entra no menu e na rota da infra. O prompt vem do `InfraSector` (`infraJarvisSpecialist` em `infra_jarvis_screen.dart`) e o servidor monta o contexto por `system_key` (`servidor/src/mentor/infra-context.js`). Ações liberadas em `infra-actions.js` (`infra_salvar_nicho`, `infra_salvar_dor`, `infra_salvar_persona`, e as sensíveis `infra_salvar_oferta`, `infra_salvar_camada`, `infra_conectar_modulo`, que exigem confirmação do usuário via `INFRA_RISKY_TYPES`) e `infra_criar_tarefa` em `triforce_mentor_routes.js`. Marca e criação de módulo novo continuam manuais. Operação real (`ig_*`) só existe no ImobGrowth |
| Mercado/Nicho | O texto das telas vem do `InfraSector`; o cadastro do mercado é pelo seed |

## Limites conhecidos
- Cada infra tem o seu **Banco de Módulos** (filtrado por `product` = chave da infra).
- Versões, Logs de Erros e Sites dependem de um app; ficam de fora até existir.
- Algumas cores internas das telas de nicho ainda usam o azul do ImobGrowth.
- O primeiro acesso a Mercado cria infra e mercado no banco do dono logado: teste com banco local isolado, nunca na VPS (ver `docs/produtos/triforce/GROWTH-RESTAURANTE-ROTEIRO-TESTE.md`).
- Se houver 3 ou mais infras, vale mover o `InfraSector` para o banco (JSON por infra), para criar infra sem deploy.
