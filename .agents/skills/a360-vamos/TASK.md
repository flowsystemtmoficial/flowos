# Task: /a360:vamos — Orquestração de Milestone

## Checklist de Etapas

### Fase 0: Pré-Checagem (Gate 0)
- [ ] Validar se a árvore de trabalho (`git status`) está limpa.
- [ ] Rodar o smoke test de base (garantir zero erros de compilação antes de iniciar).
- [ ] Ler o `docs/ROADMAP.md` e identificar os slots do Milestone alvo.

### Fase 1: Decomposição & Contratos
- [ ] Verificar se todos os slots em `specs/slots/<M>/` têm:
  - `BRIEF.md`
  - `CONTRACT.md`
  - `TERRITORY.txt`
  - `DEPENDS-ON.txt`
  - `STATUS.txt`
- [ ] Executar o Gate 1: `node scripts/ai-team/cli.js verify-contracts <M>`.

### Fase 2: Execução em Waves (Scheduling)
- [ ] Wave 1: Disparar slots com `DEPENDS-ON: -`.
- [ ] Executar o papel do Dev para cada slot ativo dentro do seu território.
- [ ] Rodar checagem de território: `node scripts/ai-team/cli.js zoning <M> <slot>`.
- [ ] Mudar status para `IN_REVIEW`.

### Fase 3: Auditoria Independente (Gate 2)
- [ ] Acionar o papel do Revisor (modo clean-room).
- [ ] Se aprovado: atualizar status para `APPROVED`.
- [ ] Se reprovado: devolver com lista de correções para o Dev.

### Fase 4: Reconciliação & HTC
- [ ] Acionar o papel do Integrador: conectar rotas, barrels e zonas neutras.
- [ ] Rodar o smoke test integrado.
- [ ] Apresentar o Human Testing Checkpoint (HTC) para aprovação final do fundador.
