# Brief: Slot 01 - Backend de Mercados, Contexto Setorial, Jornada e Nichos Estruturados
- **Milestone:** M2
- **Responsável:** PO / Arquiteto

## 1. Problema de Negócio & Objetivo
Permitir que cada Mercado no Triforce Business armazene, além de título e descrição:
- Indicadores de contexto do setor (`sector_context_json`, ex.: `+500 mil clínicas e consultórios`, `30% de no-show médio na agenda`).
- As 5 etapas da jornada operacional do mercado (`value_chain_json`: Atrai, Captura, Converte, Entrega, Fideliza) com seus respectivos itens.
- A lista estruturada de Nichos (`niches_json`), onde cada nicho possui as abas Oportunidade, Solução e A Conta (Simulador de Oportunidade + Implantação/Recorrência), atualizando automaticamente a contagem de nichos do mercado.

## 2. Cenários de Aceitação
- **Cenário 1**: Salvar mercado com `sector_context_json`, `value_chain_json` e `niches_json` preserva os dados JSON estruturados em `details` com validação de tamanho seguro.
- **Cenário 2**: Compatibilidade total com campos legados de `details` e contagem dinâmica de nichos (`niche_count`).
