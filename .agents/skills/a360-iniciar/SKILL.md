---
name: a360-iniciar
description: Inicializa um projeto ou módulo sob a metodologia da Fábrica de Software Multi-Agente A360.
---

# Skill: /a360:iniciar

Use esta skill quando o usuário solicitar `/a360:iniciar` ou quiser preparar o repositório/módulo para a arquitetura multi-agente.

## Fluxo de Execução
1. **Entrevista com o Fundador (Papel: CTO & PO)**:
   - Identificar o problema central, usuários-alvo e regras de ouro.
   - Definir a stack oficial e limites de infraestrutura.
2. **Criação de Documentos Mestres**:
   - Criar ou atualizar `docs/EMPRESA.md` (Contexto do negócio).
   - Criar ou atualizar `docs/PRODUCT-MAP.md` (Jornadas e telas principais).
   - Criar ou atualizar `docs/ROADMAP.md` (Divisão em Milestones: M1, M2...).
   - Criar a pasta base de slots: `specs/slots/`.
3. **Validação do Estado Verde (Greenfield Check)**:
   - Rodar verificação de integridade do projeto (`git status`, typecheck/build inicial).
   - Garantir que a base está limpa antes de criar o primeiro slot.

## Checklist de Conclusão
- [ ] `docs/EMPRESA.md` preenchido.
- [ ] `docs/PRODUCT-MAP.md` validado.
- [ ] `docs/ROADMAP.md` aprovado com M1 detalhado.
- [ ] Base pronta para receber `/a360:vamos M1`.
