# Brief: Slot 02 - Modelos de Domínio de Mercado, Contexto Setorial, Cadeia de Valor e Nichos
- **Milestone:** M2
- **Responsável:** PO / Arquiteto

## 1. Problema de Negócio & Objetivo
Modelar em Dart (`business_market.dart`) todas as estruturas de dados tipadas para:
1. Contexto do Setor (`MarketSectorStat`: valor em destaque + descrição, com presets de exemplo como `+500 mil clínicas e consultórios`, `+70 mil estúdios e academias`, `+90 mil farmácias no Brasil`, `30% de no-show médio na agenda`).
2. Jornada / Funil Operacional do Mercado (`MarketValueChain`: `Atrai`, `Captura`, `Converte`, `Entrega`, `Fideliza`, com itens adicionáveis via `+` e presets padrão).
3. Nicho Estruturado (`MarketNiche`) com:
   - Contagem automática de nichos no mercado (`marketNicheCount`).
   - Aba **Oportunidade**: `A TESE DA OPORTUNIDADE`, `ONDE O NEGÓCIO PERDE VALOR` (itens com `titulo`, `efeitoNoNegocio` e `ondeInvestigarIa`), e `QUEM PRECISA ENXERGAR ESSE VALOR`.
   - Aba **Solução**: `UMA OPERAÇÃO, DO INÍCIO AO FIM` (`01 / CONTEXTO`, `02 / QUALIFICAÇÃO`, `03 / PRÓXIMO PASSO`, `04 / ACOMPANHAMENTO`, `05 / CONTINUIDADE`), `O QUE VOCÊ PODE VENDER` (`COMECE COM UM RECORTE` e `ACOMPANHE O RESULTADO`), e `LEVE ESTAS PERGUNTAS À PRIMEIRA CONVERSA`.
   - Aba **A conta**: `SIMULADOR DE OPORTUNIDADE` (`oportunidadesPorMes`, `melhoraConversaoPercent`, `margemContribuicaoPorVenda`, cálculo de `contribuicaoAdicionalMes` e `vendasAdicionaisMes`, observação legal/operacional) + `01 / IMPLANTAÇÃO` e `02 / RECORRÊNCIA`.

## 2. Cenários de Aceitação
- Serialização e desserialização resiliente de/para `details` do Mercado.
- Cálculo exato do Simulador de Oportunidade.
