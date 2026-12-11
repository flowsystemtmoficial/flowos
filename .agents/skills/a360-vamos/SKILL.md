---
name: a360-vamos
description: Executa um Milestone completo (M1, M2...) em MODO C (Autônomo com Watchdog), orquestrando Decompose, Contratos, Devs, Revisor, Integrador e finalizando no HTC.
---

# Skill: /a360:vamos (Modo C - Autônomo com Watchdog)

Use esta skill quando o usuário solicitar `/a360:vamos <Milestone>` (ex: `/a360:vamos M1`).

> ⚡ **DIRETIVA DO MODO C (AUTÔNOMO)**:
> Esta skill opera em **modo contínuo e autônomo**. O Antigravity NÃO deve parar a cada etapa para perguntar "posso continuar?" ou pedir aprovação de código intermediário. Apenas pare se houver dúvida de produto insolúvel (Triage) ou ao atingir a **Caixa Verde final (HTC)**.

---

## 🔄 Fluxo de Execução do Modo C

### 1. Lock do Repositório
- Executar: `node scripts/ai-team/cli.js lock <Milestone>`
- Se o repo já estiver travado por outro processo há menos de 30 minutos, interromper com aviso.

### 2. Gate 1 (Contratos & Territórios)
- Executar: `node scripts/ai-team/cli.js verify-contracts <Milestone>`
- Se algum contrato estiver ausente, com tipos frouxos (`any`) ou houver sobreposição de territórios:
  - O **Arquiteto** corrige os contratos em `specs/slots/<Milestone>/` antes de avançar.

### 3. Scheduler de Waves
- Executar: `node scripts/ai-team/cli.js scheduler <Milestone>`
- Identifica a ordem de execução das Waves (Wave 1: sem dependências; Wave 2: depende da Wave 1...).

### 4. Ciclo de Execução por Wave (Workers + Revisor + Integrador)
Para cada **Wave**:
1. **Worker (Dev)**:
   - Implementa o código estritamente dentro do `TERRITORY.txt` de cada slot.
   - Atualiza `STATUS.txt` para `IN_REVIEW`.
   - Registra os arquivos gerados em `ARTIFACTS.md`.
2. **Gate 2 (Revisor Independente - Clean-Room)**:
   - Executa `node scripts/ai-team/cli.js zoning <Milestone> <slot>`.
   - Se o Revisor REPROVAR:
     - O **Dev** autocorrige a violação (máx. 2 tentativas de autocura).
   - Se o Revisor APROVAR:
     - Marca `STATUS.txt` como `APPROVED`.
3. **Reconciliação (Integrador)**:
   - O Integrador conecta barrels, rotas e índices centrais (zonas neutras).
   - Executa o smoke test do módulo.

### 5. Finalização & Liberação do Lock
- Executar: `node scripts/ai-team/cli.js unlock`
- Gerar o sumário da Milestone em `specs/slots/<Milestone>/SUMMARY.md`.

### 6. Caixa Verde (HTC - Human Testing Checkpoint)
- Exibir ao Fundador o Artifact do HTC:
  - 🟩 **Status**: Integrado e aprovado no Gate 2.
  - 📋 **Tabela de Slots e Arquivos**: O que foi entregue por slot.
  - 🧪 **Roteiro de Teste Visual**: Passos exatos para o fundador validar no navegador ou dispositivo.
  - 🚀 **Próxima Ação**: Aguardando aprovação humana para `/a360:deploy`.
