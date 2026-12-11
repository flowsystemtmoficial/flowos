# Guidelines: /a360:codar — Regras de Ouro do Dev

1. **Nunca invada o território alheio**:
   - Se você precisa que outro arquivo seja alterado (ex: uma rota geral), informe no `ARTIFACTS.md` para que o **Integrador** faça a ligação. Não altere arquivos fora do seu `TERRITORY.txt`.
2. **Nunca invente campos fora do contrato**:
   - Se faltar um campo no `CONTRACT.md`, escale para o Arquiteto antes de continuar.
3. **Prevenção de vazamento de memória**:
   - Sempre declare `.dispose()` para `TextEditingController`, `ScrollController`, timers e imagens de canvas.
