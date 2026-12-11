# Task: /a360:codar — Ciclo de Vida do Dev

## Etapas de Implementação
1. **Leitura dos Artefatos de Entrada**:
   - `BRIEF.md`: Entender os cenários de negócio.
   - `CONTRACT.md`: Respeitar assinaturas, DTOs e retornos.
   - `TERRITORY.txt`: Memorizar os únicos caminhos onde arquivos podem ser tocados.
2. **Atualização de Estado**:
   - Alterar `STATUS.txt` de `READY` para `IN_PROGRESS`.
3. **Codificação com Rigor**:
   - Implementar models, data sources, controllers e telas dentro do território.
   - Aplicar `GlassContainer`, Dark Theme e paleta neon do flavor ativo.
4. **Verificação Local do Dev (Auto-Check)**:
   - Rodar checagem de zoning: `node scripts/ai-team/cli.js zoning <M> <slot>`.
   - Rodar typecheck/analisador do Flutter ou backend.
5. **Finalização do Slot**:
   - Criar `specs/slots/<M>/<slot>/ARTIFACTS.md` listando os arquivos criados/alterados.
   - Alterar `STATUS.txt` para `IN_REVIEW`.
   - Convidar o Revisor: `/a360:revisar <slot>`.
