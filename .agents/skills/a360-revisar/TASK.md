# Task: /a360:revisar — Auditoria Clean-Room

## Roteiro do Revisor
1. **Leitura de Contrato & Território**:
   - Abrir `specs/slots/<M>/<slot>/CONTRACT.md` e `TERRITORY.txt`.
2. **Inspeção de Diferenças**:
   - Rodar `git diff --name-only` para identificar os arquivos tocados.
   - Executar `node scripts/ai-team/cli.js zoning <M> <slot>`.
3. **Auditoria de Código**:
   - Verificar tipagens: sem `any`, sem `dynamic` sem cast, sem `as` perigoso.
   - Verificar ciclo de vida: `dispose()` chamado em controllers, timers e imagens de canvas.
   - Verificar Empty States e tratamento de erro nas chamadas assíncronas.
4. **Veredito**:
   - Escrever `specs/slots/<M>/<slot>/REVIEW.md`.
   - Atualizar `STATUS.txt` para `APPROVED` ou `REJECTED`.
