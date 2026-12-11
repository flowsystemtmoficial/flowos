# Brief do Slot: [Nome do Slot]
- **Milestone:** M1
- **Responsável:** PO

## 1. Problema de Negócio & Objetivo
[Descreva qual dor este slot resolve e o que ele entrega para o usuário]

## 2. Cenários de Aceitação (Gherkin)
- **Cenário 1: Fluxo Principal (Caminho Feliz)**
  - *Dado que* o usuário acessa o recurso X
  - *Quando* preenche os campos obrigatórios e submete
  - *Então* o recurso é persistido e a UI exibe confirmação.

- **Cenário 2: Tratamento de Erro / Validação**
  - *Dado que* o usuário tenta submeter dados inválidos ou sem conexão
  - *Quando* clica em salvar
  - *Então* mensagens de erro amigáveis são exibidas sem travamento.

- **Cenário 3: Estado Vazio (Empty State)**
  - *Dado que* ainda não há registros
  - *Quando* a tela carrega
  - *Então* exibe empty state contextualizado com botão de ação.
