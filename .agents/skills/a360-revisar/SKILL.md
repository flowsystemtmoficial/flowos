---
name: a360-revisar
description: Executa o protocolo de revisão independente (Gate 2) sem alterar código, emitindo parecer binário.
---

# Skill: /a360:revisar

Use esta skill para auditar um slot pronto ou um conjunto de alterações antes da integração.

## Protocolo de Execução
1. **Identificar o Slot Alvo**:
   - Ler `specs/slots/<Milestone>/<slot>/BRIEF.md`, `CONTRACT.md` e `TERRITORY.txt`.
2. **Inspeção de Diferenças (`git diff`)**:
   - Listar todos os arquivos modificados.
   - **Trava de Território**: Se algum arquivo estiver fora de `TERRITORY.txt`, reprovar imediatamente com alerta de `ZONING_BREACH`.
3. **Auditoria de Contrato**:
   - Verificar se as assinaturas de funções, tipos e status HTTP batem com `CONTRACT.md`.
4. **Auditoria de Resiliência & Estilo**:
   - Conferir se há vazamento de memória (disposes ausentes).
   - Conferir se há dependências circulares.
   - Conferir tratamento de estados de erro e loading na UI.
5. **Emissão do Veredito**:
   - Gerar o parecer em `specs/slots/<Milestone>/<slot>/REVIEW.md`.
   - Atualizar `STATUS.txt` para `APPROVED` ou `REJECTED`.
