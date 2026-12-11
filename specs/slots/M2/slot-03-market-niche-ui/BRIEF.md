# Brief: Slot 03 - Interface Minimalista em 3 Colunas, Tela Dedicada do Mercado e Gaveta Lateral de Nichos
- **Milestone:** M2
- **Responsável:** PO / Dev Frontend

## 1. Problema de Negócio & Objetivo
Refinar a experiência visual de **Mercados** (`BusinessMarkets`, `BusinessMarketCard`, `MarketEditor` e `MarketNicheView`) com foco em design executivo, minimalismo e navegação fluida Master-Detail:

1. **Grid em 3 Colunas & Cards Minimalistas (`BusinessMarkets` & `BusinessMarketCard`)**:
   - Exibição dos mercados em **3 colunas** em telas amplas (2 colunas em tablets/telas médias e 1 coluna no mobile).
   - Card minimalista, criativo e escaneável:
     - Header com status, título do mercado, badge de contagem de nichos (`X nicho(s)`) e selo compacto D.D.R.A.
     - Descrição enxuta (máx. 2 linhas) e destaques rápidos do Contexto do Setor em mini-chips.
     - Trilha minimalista das 5 etapas da Jornada (`Atrai · Captura · Converte · Entrega · Fideliza`).
     - Pílulas de acesso rápido aos nichos + indicador de potencial mensal combinado.
     - Botão principal de destaque **`Visualizar Mercado`** (que abre a tela dedicada do mercado) e ações secundárias discretas (Mentor, Editar, Excluir).

2. **Tela Dedicada do Mercado (`MarketDetailScreen`)**:
   - Ao clicar em **`Visualizar Mercado`** (ou em um nicho do card), abre uma tela dedicada imersiva do Mercado contendo:
     - Header executivo com título, descrição, status, D.D.R.A, atalhos para Tese (1 a 5), Mentor, Vínculos de Infraestrutura e Edição.
     - Painel completo de **Contexto do Setor** com cards de indicadores e adição rápida (`+ Contexto` / `Carregar exemplos do setor`).
     - Painel interativo da **Jornada do Mercado (`Atrai · Captura · Converte · Entrega · Fideliza`)** com botão `+` em cada etapa.
     - Seção de **Nichos do Mercado** em cards elegantes com resumo da tese, perdas de valor, retorno estimado (`+R$ X/mês`) e botões para abrir as abas `Oportunidade`, `Solução` e `A conta`.

3. **Abertura Lateral do Nicho (`MarketNicheSideSheet` / Split View Lateral)**:
   - Dentro da Tela Dedicada do Mercado, clicar em um Nicho (ou em `Adicionar nicho`, ou em qualquer chip `Oportunidade`, `Solução`, `A conta`) abre o **Playbook do Nicho de maneira lateral** (painel deslizante à direita com transição suave, mantendo o Mercado visível ao fundo/esquerda e permitindo alternar entre nichos sem sair da tela).
   - O painel lateral do Nicho contém as 3 abas completas:
     - **`Oportunidade`**: `A TESE DA OPORTUNIDADE`, `ONDE O NEGÓCIO PERDE VALOR` (`EFEITO NO NEGÓCIO` + `ONDE INVESTIGAR IA`) e `QUEM PRECISA ENXERGAR ESSE VALOR`.
     - **`Solução`**: `UMA OPERAÇÃO, DO INÍCIO AO FIM` (`01 / CONTEXTO` a `05 / CONTINUIDADE`), `O QUE VOCÊ PODE VENDER` (`COMECE COM UM RECORTE` e `ACOMPANHE O RESULTADO`) e `LEVE ESTAS PERGUNTAS À PRIMEIRA CONVERSA`.
     - **`A conta`**: `SIMULADOR DE OPORTUNIDADE` reativo com `CONTRIBUIÇÃO ADICIONAL / MÊS`, aviso obrigatório e blocos `01 / IMPLANTAÇÃO` e `02 / RECORRÊNCIA`.
