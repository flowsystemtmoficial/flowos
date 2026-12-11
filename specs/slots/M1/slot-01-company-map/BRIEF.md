# Brief: Slot 1 - Company Map Persistence & Canvas
- **Milestone:** M1
- **Responsável:** PO

## 1. Problema de Negócio & Objetivo
Permitir que o Gabriel / Sócio estruture o mapa da empresa e parceiros B2B visualmente, persistindo dados na VPS sem perda de estado.

## 2. Cenários de Aceitação
- **Cenário 1: Edição e Salvamento do Canvas**
  - *Dado que* o usuário abre o diálogo do Company Map
  - *Quando* altera as propostas de valor, canais ou parceiros e clica em salvar
  - *Então* o backend grava as informações e o estado reativo é atualizado na tela.

- **Cenário 2: Associação com Lead**
  - *Dado que* um lead comercial é cadastrado
  - *Quando* associado a uma empresa parceira
  - *Então* o mapa exibe o link direto entre eles.
