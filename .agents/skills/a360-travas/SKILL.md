---
name: a360-travas
description: Executa a verificação automatizada de guardrails (Zoning, Gates e Smoke Tests).
---

# Skill: /a360:travas

Use esta skill para inspecionar travas de segurança e integridade do repositório antes de merges e deploys.

## Checklist Automatizado
1. **Travas de Zoning**:
   - Compara arquivos no `git status`/`git diff` com a lista autorizada em `TERRITORY.txt`.
2. **Travas de Tipagem (Typecheck)**:
   - Garante zero erros de TypeScript (`tsc --noEmit`) ou Dart (`flutter analyze`).
3. **Travas de Higiene**:
   - Detecta `debugger`, `console.log` acidentais ou credenciais em texto claro.
4. **Travas de Barrels e Zonas Neutras**:
   - Garante que exports públicos não contêm referências quebradas.
