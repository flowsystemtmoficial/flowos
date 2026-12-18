# FitFlow — Documento da Oferta Atual

> Gerado em 2026-10-17 a partir do código (`frontend/lib/fitflow`, `servidor/src/routes/fitflow_routes.js`, `servidor/src/communications`) e da memória do projeto.
> Itens marcados **[A CONFIRMAR]** não puderam ser verificados no código e devem ser validados antes de ir para uma análise externa.

---

## 1. O que é

Plataforma de gestão para CTs, academias e escolas de artes marciais/fitness, entregue como **app white-label** (marca do próprio CT) em **PWA + APK Android**, com painel administrativo, app do aluno e atendimento automatizado por WhatsApp.

- Cliente-piloto em produção: **JOHNTOPTEAM** (Fenix, `ct_code` 4892).
- Stack: Flutter (flavor `fitflow`, router/auth isolados) + backend Express/PostgreSQL (`db_fitflow`) emulando contratos Convex, na VPS.
- Multi-tenant por `organization_id` / CT.

## 2. Público-alvo

| Segmento | Dor principal | Módulo que resolve |
|---|---|---|
| Dono de CT / academia de lutas | Inadimplência, controle manual de mensalidades | Financeiro + cobrança WhatsApp/Pix |
| Gestor de eventos/graduações | Inscrições, chaves de torneio | Add-on Eventos & Graduações |
| Professor/instrutor | Chamada, turmas, evolução de faixa | Turmas, chamada facial, graduação |
| Aluno | Pagar, ver aulas, acompanhar evolução | App do aluno |

## 3. Planos de assinatura da plataforma

Valores definidos no backend (`platformSubscription:getMyPlan`) e limites em `PLATFORM_PLAN_LIMITS`.

| Plano | Preço/mês | Alunos ativos | Instrutores | Destaques |
|---|---|---|---|---|
| **Starter** (`basico`) | R$ 50,00 | até 50 | até 3 | App white-label, Análise Financeira, Play Store + PWA |
| **Growth** | R$ 97,00 | até 100 | até 5 | + Mensalidades completas, chamada facial por foto, PWA personalizado, suporte WhatsApp |
| **Pro** | R$ 147,00 | até 200 | até 10 | + Gestão avançada de mensalidades, módulo Marketing e tutoriais, suporte prioritário |
| **Elite** (`white-label`) | R$ 247,00 | ilimitado | ilimitado | + Relatórios consolidados, dashboards de BI, suporte VIP 24/7 |

Observações:
- Upgrade por **Pix** gerado na própria plataforma (`createUpgradePixPayment` / `checkUpgradePaymentStatus`).
- `white-label` é alias interno de `elite`.
- Tela de gate para assinatura FGA vencida: `fga_subscription_gate_page.dart`.
- **[A CONFIRMAR]** Valor de setup/implantação, fidelidade e política de cancelamento (existe fluxo de cancelamento de membership, mas não há preço de setup no código).
- Inconsistência a corrigir: o provider Flutter (`fitflow_platform_plan_provider.dart`) só reconhece `pro` no fallback offline; Growth/Elite caem como Starter se a API falhar.

## 4. Add-ons pagos (assinatura mensal separada)

| Add-on | Preço/mês | Entrega |
|---|---|---|
| **Eventos & Graduações** | R$ 39,90 | Exames de faixa, inscrições com Pix automático, chaves de torneio automáticas, certificados digitais |
| **Patrocinadores** | R$ 29,90 | Telão de patrocinadores na TV, vitrine no site público, branding em cards de luta, planos Bronze/Prata/Ouro |
| **Loja** | R$ 29,90 | Loja virtual do CT (produtos, pedidos) |

Teto teórico de ticket mensal (Elite + 3 add-ons): **R$ 346,70**.

## 5. Funcionalidades — Painel Administrativo

**Gestão**
- Alunos (cadastro, detalhe, edição, foto, e-mail validado), turmas, modalidades, planos de mensalidade, instrutores/admins do CT.
- Cupons de desconto, venda assistida (bottom sheet), onboarding guiado do CT.
- Graduação/faixas, galeria de resultados e depoimentos.

**Financeiro**
- Controle de pagamentos, faturas (detalhe), relatório financeiro, analytics (funil de pagamento, evolução, distribuição por modalidade/categoria, horários de pico, saúde do negócio, lotação).
- Integrações de recebimento: **Mercado Pago**, **Pix estático**, **VZaps**.

**Operação e Atendimento**
- Agenda de operação, Atendimento WhatsApp (caixa de entrada), automação WhatsApp, Instagram (DM) como segundo canal, pipeline de leads (Kanban).
- Chamada por **foto/reconhecimento facial**; cadastro facial pelo aluno.
- Command Center (carrossel de atalhos) e bot assistente (`fitflow_bot.dart`).

**Marketing**
- Site público do CT (config, preview), tutoriais, resultados de marketing, patrocinadores, link de download do app.

**Eventos / Loja / Patrocínio** (add-ons) — telas completas de criação, inscrições, chaves, exportação, pedidos, planos de patrocínio.

## 6. Funcionalidades — App do Aluno

Dashboard, plano/fatura com Pix, frequência, aulas, jornada de graduação, ranking, meta semanal, eventos, loja, tutoriais, perfil, registro facial, onboarding, instalação PWA, atualização OTA de APK.

## 7. Comunicação automatizada (WhatsApp / Instagram)

Estado em 2026-10-15, produção JOHNTOPTEAM:

| Capacidade | Status |
|---|---|
| WhatsApp (Evolution API v2.3.7 patchada, QR) | **Ativo** (state open) |
| Cobrança automática (véspera, vencimento, atrasadas) | Implementada; ativação pelo admin do CT |
| Atendimento por regras (catálogo de planos, link do app/APK, horários) | Ativo (regras) |
| Conferência de comprovantes / promessas de pagamento | Implementado, com aprovação humana |
| Cadastro de aluno pelo WhatsApp do admin (ficha + foto) | Publicado |
| Relatório diário e múltiplos números admin (até 10 extras) | Publicado |
| Instagram DM oficial | Implementado; **Meta não homologada** (faltam credenciais do app Meta) |
| **IA real (Gemini)** | **DESLIGADA** — atendimento é por regras; Gemini só validado com dados fictícios |

Salvaguardas: janela de 24h, limites próprios (100 envios/dia/CT, 12/hora por contato, 10s entre envios), negociação e exceções financeiras sempre vão ao administrador, sem baixa automática de pagamento.

## 8. Diferenciais

1. **White-label real** com APK próprio por CT, publicado em `/baixar`, com OTA.
2. **Cobrança + Pix + WhatsApp integrados** (reduz inadimplência sem sair do app).
3. **Chamada facial por foto** (a partir do Growth).
4. **Vertical de lutas**: faixas, graduações, chaves de torneio, patrocínio em cards de luta.
5. **Preço de entrada baixo** (R$ 50) com escada clara de upgrade.
6. **Camada de dados** conectada à plataforma de mentoria/negócio (24 fontes por CT, somente leitura, com autorização do dono).

## 9. Pontos fracos / riscos para a análise

- **Dependência de infraestrutura própria**: 1 vCPU / 2 GB na VPS, estabilidade 72h e backup externo ainda pendentes. Piloto limitado a ~1–3 CTs.
- **Evolution API/Baileys é não-oficial**: risco de banimento de número e quebra de pareamento; não é a WhatsApp Business API oficial.
- **IA real não liberada**: não vender "atendimento com IA" como entregue.
- **Instagram sem homologação Meta**.
- **Publicação do frontend**: Vercel CLI ausente na máquina de desenvolvimento; deploy depende do Dashboard.
- **Cliente único em produção**: sem prova de retenção, churn ou NPS.
- Limites de alunos baixos nos tiers inferiores podem forçar upgrade precoce (ou churn) em CTs de 50–60 alunos.
- Inconsistência de fallback de plano no Flutter (ver §3).

## 10. Pontos a decidir antes da análise (faltam no repositório)

- [ ] Setup/implantação, fidelidade, multa/política de cancelamento.
- [ ] Taxas de gateway (Mercado Pago) e quem as absorve.
- [ ] Custo de WhatsApp/IA por CT e se entra em algum plano ou vira add-on.
- [ ] Concorrentes de referência e posicionamento de preço (nenhuma análise de mercado no repositório).
- [ ] Métricas reais do JOHNTOPTEAM: alunos ativos, inadimplência antes/depois, % de cobranças recuperadas.
- [ ] SLA de suporte prometido por plano (hoje apenas descrito em texto: WhatsApp / prioritário / VIP 24/7).
- [ ] Roadmap público (IA, Instagram, app iOS).

## 11. Fontes no código

- Planos/limites: `servidor/src/routes/fitflow_routes.js` (`PLATFORM_PLAN_LIMITS`, `platformSubscription:getMyPlan`).
- Add-ons: `frontend/lib/fitflow/features/admin/widgets/{event,sponsor,store}_addon_upgrade_sheet.dart`.
- Comunicação: `servidor/src/communications/fitflow-*.js`, `.agents/memory/communications-ai.md`.
- Dados/mentoria: `.agents/memory/triforce-business.md`, `docs/produtos/fitflow/fitflow-infrastructure-data.md`.
