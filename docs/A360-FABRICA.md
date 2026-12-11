# Fábrica de Software Multi-Agente A360 (Antigravity Engine)

Bem-vindo à esteira de desenvolvimento autônomo e colaborativo baseada em multi-agentes no ecossistema FlowOS.

---

## ⚡ Modo C (Autônomo com Watchdog) — Como Funciona

No **Modo C**, ao digitar `/a360:vamos <Milestone>`, o Antigravity assume a orquestração **de ponta a ponta sem interrupções manuais intermediárias**:

```
[Lock Repo] ──> [Gate 1: Contratos] ──> [Scheduler: Waves] ──> [Dispatch Slots (Devs)]
                                                                          │
[Caixa Verde: HTC] <── [Reconcile & Smoke] <── [Gate 2: Revisor] <── [Autocura / Watchdog]
```

1. **Lock**: Bloqueia o repositório contra conflitos paralelos (`.ai-team.lock`).
2. **Gate 1**: Valida contratos, interfaces e delimitação de territórios disjuntos (`CONTRACT.md` + `TERRITORY.txt`).
3. **Scheduler de Waves**: Agrupa slots por dependência cronológica (`DEPENDS-ON.txt`).
4. **Execução Blindada**: Cada slot é implementado estritamente dentro do seu território.
5. **Gate 2 (Revisor Clean-Room)**: Auditoria automática de zoning e contratos. Se reprovado, o Dev autocorrige (máx. 2 tentativas).
6. **Reconcile**: O Integrador conecta barrels, rotas e índices de zonas neutras.
7. **Unlock & Caixa Verde (HTC)**: Libera o lock e entrega o painel de teste humano para o fundador validar visualmente.

---

## 🚀 Comandos Rápidos

| Comando | Descrição | O que acontece |
| :--- | :--- | :--- |
| **`/a360:iniciar`** | Novo Projeto ou Módulo | O **CTO** e o **PO** alinham escopo e geram o `PRODUCT-MAP.md`. |
| **`/a360:vamos <M>`** | **Executar Milestone (Modo C)** | Executa o ciclo autônomo completo até a Caixa Verde (HTC). |
| **`/a360:codar <slot>`** | Implementar Slot Avulso | O **Dev** implementa estritamente dentro do território do slot. |
| **`/a360:revisar <slot>`** | Revisão Independente (Gate 2) | O **Revisor** audita em modo *clean-room* e emite veredito binário. |
| **`/a360:travas`** | Verificar Guardrails | Checagem instantânea de Contratos, Zoning e Locks. |
| **`/a360:handoff`** | Transferir Contexto | Empacota o estado da sessão em `docs/HANDOFF.md`. |
| **`/a360:retomar`** | Continuar Trabalho | Restaura o contexto a partir do último handoff. |
| **`/a360:deploy`** | Publicar na VPS | Aciona deploy seguro via MCP HTTPS ou pipeline CI/CD. |

---

## 🎭 Papéis Ativos (`.agents/personas/`)
1. [CTO](file:///.agents/personas/cto.md): Escopo macro, milestones e governança.
2. [PO](file:///.agents/personas/po.md): Regras de negócio, fluxos e critérios de aceitação.
3. [Arquiteto](file:///.agents/personas/arquiteto.md): Contratos (`CONTRACT.md`) e territórios (`TERRITORY.txt`).
4. [Dev](file:///.agents/personas/dev.md): Implementação blindada dentro do território.
5. [Revisor](file:///.agents/personas/revisor.md): Veredito binário imparcial (*clean-room*).
6. [Integrador](file:///.agents/personas/integrador.md): Reconciliação, barrels e zonas neutras.

---

## 🛡️ Guardrails e Travas de Segurança (`scripts/ai-team/cli.js`)
- `node scripts/ai-team/cli.js lock <M>`: Cria trava de sessão ativa.
- `node scripts/ai-team/cli.js verify-contracts <M>`: Validação do Gate 1.
- `node scripts/ai-team/cli.js scheduler <M>`: Divisão automática em Waves.
- `node scripts/ai-team/cli.js zoning <M> <slot>`: Validação de território do Gate 2.
- `node scripts/ai-team/cli.js unlock`: Liberação de trava.
