# Contrato Técnico: Slot 01 - Backend Market Service
- **Milestone:** M2
- **Responsável:** Arquiteto

## 1. Campos Adicionais em `marketFields` (`servidor/src/business/market-service.js`)
- `sector_context_json`: string JSON até `20000` caracteres (lista de `{ value: string, label: string }`).
- `value_chain_json`: string JSON até `20000` caracteres (mapa/lista das 5 etapas: `atrai`, `captura`, `converte`, `entrega`, `fideliza`).
- `niches_json`: string JSON até `100000` caracteres (lista de objetos `MarketNiche` com `id`, `name`, `description`, `oportunidade`, `solucao`, `conta`).

## 2. Garantias
- Preserva todos os campos anteriores de `marketFields`.
- Sem uso de tipos frouxos não validados; `text(value, max)` valida tipo string e limite máximo.
