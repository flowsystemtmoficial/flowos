# Roadmap Estratégico — Fábrica A360 / FlowOS

> Este roadmap define os marcos de entrega (Milestones) ordenados por impacto em receita e estabilidade de infraestrutura. Cada milestone é executado via `/a360:vamos <Milestone>`.

---

## 🎯 Visão Resumida dos Milestones

```mermaid
graph TD
    M1["M1: Triforce Business & Alinhamento B2B<br>Status: PRONTO PARA EXECUÇÃO"] --> M2["M2: Motores de Retenção & Cobrança<br>FitFlow Anti-Lobo + Sentinela GPS"]
    M2 --> M3["M3: Expansão Vertical<br>AutoFlow O.S. + GrillFlow PDV Offline"]
    M3 --> M4["M4: Catálogo de Apps One-Click<br>Provisionamento White-label Automatizado"]
```

---

## 📍 M1: Triforce Business & Alinhamento B2B
> **Objetivo:** Consolidar a esteira comercial, matriz de empresas e prospecção de parceiros para geração de caixa imediato.

- **Slot 1 (`slot-01-company-map`)**:
  - Validação e persistência completa do Canvas de Empresas Sócias (`company_map.dart`).
  - Associação fluida entre empresas do grupo e contatos de leads.
- **Slot 2 (`slot-02-lead-diagnosis`)**:
  - Modal de diagnóstico de maturidade de leads B2B (`lead_diagnosis_dialog.dart`).
  - Geração de proposta de valor automatizada com base nas dores identificadas.
- **Slot 3 (`slot-03-business-routes-guard`)**:
  - Blindagem de autenticação JWT e validação de schema em `alinhamento_business_routes.js` na VPS.
- **Critério de Saída (HTC M1)**:
  - Cadastro de empresa e diagnóstico de lead funcionando de ponta a ponta sem erros de console ou 401.

---

## 📍 M2: Motores de Retenção & Cobrança Ativa
> **Objetivo:** Blindar o churn no FitFlow e garantir inadimplência zero no Sentinela GPS.

- **Slot 1 (`slot-01-fitflow-lobo-mau`)**:
  - Régua de comunicação automática no WhatsApp para alunos com 7, 14 e 21 dias sem check-in.
  - Painel de resgate de alunos no dashboard do gestor do CT.
- **Slot 2 (`slot-02-sentinela-billing-cron`)**:
  - Cron diário na VPS checando vencimentos de placas (D-10, D-5, D-3, D-1 e vencidos).
  - Envio de alertas push no app e mensagens formatadas com chave Pix no WhatsApp.
- **Critério de Saída (HTC M2)**:
  - Disparo de régua simulado em homologação com logs auditados.

---

## 📍 M3: Expansão Vertical (AutoFlow & GrillFlow)
> **Objetivo:** Levar o ecossistema para oficinas automotivas e restaurantes com máxima resiliência operacional.

- **Slot 1 (`slot-01-autoflow-os-core`)**:
  - Abertura de ordem de serviço por placa com checklist de entrada e fotos de avarias.
- **Slot 2 (`slot-02-grillflow-offline-pdv`)**:
  - Cache local de comandas para garantir operação do restaurante mesmo sem internet na cozinha.
- **Critério de Saída (HTC M3)**:
  - Abertura de O.S. completa e impressão de comanda de teste.

---

## 📍 M4: Catálogo de Apps One-Click
> **Objetivo:** Permitir que o fundador crie uma nova instância white-label em minutos via comando `/a360:criar-app`.

- Empacotamento de templates pré-configurados com branding e infraestrutura na VPS.
