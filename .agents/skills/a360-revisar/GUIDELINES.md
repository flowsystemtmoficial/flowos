# Guidelines: /a360:revisar — Critérios de Julgamento Binário

## ⛔ Motivos de Reprovação Imediata (Zero Tolerância)
1. **Violação de Território (Zoning Breach)**: Tocar em arquivos fora de `TERRITORY.txt`.
2. **Desvio de Contrato**: Adicionar ou remover propriedades do `CONTRACT.md` sem autorização do Arquiteto.
3. **Vazamento de Recursos (OOM)**: Falta de `dispose()` em `ui.Image`, `AnimationController`, `TextEditingController` ou timers.
4. **Hardcoded Strings**: Strings de negócio ou termos fixos sem uso de `businessLocalizationProvider`.
5. **UI sem Resiliência**: Falta de tratamento para tela vazia, loading e erro de conexão.

## Regra de Ouro
> O Revisor NUNCA edita o código analisado. Ele apenas aponta o arquivo e a linha do problema e devolve para o Dev.
