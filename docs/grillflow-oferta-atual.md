# GrillFlow — Documento da Oferta Atual

> Gerado em 2026-10-17 a partir do código (`frontend/lib/features/grillflow`, `servidor/src/routes/grill_routes.js`, `grillflow-csharp/`, `frontend/clients/`) e da memória do projeto.
> Itens marcados **[A CONFIRMAR]** não puderam ser verificados no código e devem ser validados antes de ir para uma análise externa.

---

## 1. O que é

Sistema de gestão e **PDV para restaurantes, espetarias, bares e lanchonetes**, entregue como **app white-label** (marca do próprio estabelecimento) em **PWA, APK Android e desktop Windows**, cobrindo salão (mesas/comandas), caixa, balcão, delivery, cardápio, equipe, financeiro e relatórios.

- Cliente de referência no repositório: **Espetinhos Bragas** (slug `braga`, laranja `#FF4500`). **[A CONFIRMAR]** se está em produção real ou é cliente de teste (o `package_id` é `com.grillflow.teste_app`).
- Stack: Flutter (flavor `grillflow`, entrypoint `main_grillflow.dart`) + backend Express/PostgreSQL emulando contratos Convex (`grill:*`, `grill_billing:*`) na VPS + cliente desktop **C#/WPF** com SQLite offline.
- Multi-tenant por organização (`org_slug`).

## 2. Público-alvo e dores

| Segmento | Dor principal | Módulo que resolve |
|---|---|---|
| Dono de restaurante/espetaria | Controle de caixa e lucro no escuro | Caixa, Financeiro, Relatórios |
| Gerente/garçom | Mesas, comandas e pedidos em papel | Mesas, Comandas, Comanda rápida |
| Caixa | Fechamento, formas de pagamento, fiado | Caixa, Balcão, Fiado |
| Cozinha | Pedidos chegando de forma desorganizada | Impressão de pedido de cozinha |
| Estabelecimento com internet instável | PDV parar sem conexão | Modo offline + sincronização (desktop) |

## 3. Plano de assinatura

Valores definidos no backend (`GRILL_PLAN_AMOUNT` em `grill_routes.js`) e como padrão no app (`kGrillDefaultBasicPrice`).

| Plano | Preço/mês | Status |
|---|---|---|
| **Básico** (`GrillOsPlan.pdvOnly`) | **R$ 70,00** | **Único plano vendido** na tela de assinatura |
| Premium (`GrillOsPlan.allAccess`) | R$ 99,90 | Existe no backend/enum; **não é ofertado na UI** (o app força sempre `pdvOnly`) |

O Plano Básico libera: mesas, caixa, balcão, delivery, cardápio, equipe, financeiro, retaguarda e plano (`kGrillBasicPlanRoutes`). Texto comercial na tela: *"Mesas, comandas, cardápio, equipe, caixa, financeiro e relatórios."*

Cobrança e ciclo:
- Pagamento por **Pix (Mercado Pago)** gerado no app (`grill_billing:createPayment`), com QR Code, copia-e-cola e confirmação por polling.
- Faturas pendentes listadas e re-pagáveis; renovação por novo Pix.
- Expiração (`grill_os_paid_until`) → estado `EXPIRADO/BLOQUEADO` até renovar.
- Rodapé legal: *"Cancelamento fácil a qualquer momento."*

**[A CONFIRMAR]**
- Se o Premium será lançado e o que ele incluiria (hoje não há diferença funcional implementada).
- Valor de setup/implantação, fidelidade, trial/período grátis, política de reembolso.
- Custo de customização white-label (APK próprio, logo, domínio) e quem paga.
- Limites por plano (nº de mesas, usuários, produtos): **não há limites no código**; Básico é efetivamente ilimitado.

## 4. Funcionalidades

### 4.1 Salão
- **Mesas**: abrir, definir garçom, cancelar, fechar, **unir mesas**; histórico de mesas.
- **Comandas** (incluindo avulsas) e **comanda rápida**.
- Lançamento e remoção de itens do pedido.

### 4.2 Caixa e vendas
- **Abertura/fechamento de caixa** com dashboard do caixa, banner de caixa fechado.
- **Balcão** (venda no balcão), pagamento com diálogo de formas de pagamento, **recibo** com pré-visualização.
- **Fiado** (controle de valores e pagamentos parciais).
- Histórico de vendas.
- **Impressão de pedido para cozinha** (pré-visualização). **[A CONFIRMAR]** compatibilidade de impressoras térmicas / hardware.

### 4.3 Delivery
- Tela e provider de delivery. **[A CONFIRMAR]** profundidade: integração com iFood/Rappi, taxa/zona de entrega, rastreio (não identificado no código).

### 4.4 Cardápio e estoque
- Categorias (CRUD), itens (CRUD, ativar/pausar), **biblioteca de itens pré-prontos**, imagens de produto, carrossel de promoções.
- **Estoque** (tela dedicada).

### 4.5 Equipe
- Cadastro por função (garçom, cozinha, caixa etc.), detalhe, edição, ativar/desativar, remoção.

### 4.6 Financeiro e gestão
- Financeiro (lançamentos/transações), relatórios por tipo, **dados estratégicos** (`grill:getStrategicData`), retaguarda/backoffice, Command Center (atalhos), suporte, configurações do PDV.

### 4.7 Resiliência e sincronização
- Banner de offline e tela de **conflitos de sincronização** no app.
- **Desktop WPF** com SQLite local (`GrillFlow.Offline`: `SyncEngine`, `LocalDatabase`) isolado por slug.

## 5. Canais de entrega

| Canal | Detalhe |
|---|---|
| **PWA** | Deploy via Vercel (projeto GrillFlow/`gestaochef`) |
| **APK Android white-label** | APK por cliente, publicado em `/baixar`, logo em `frontend/clients/{slug}/icon.png` |
| **Windows (desktop)** | WPF self-contained (sem instalar .NET), instalador `GrillFlow-{slug}-Setup.exe`, **auto-update Velopack** via `https://api.fgaos.com.br/desktop/grillflow/{slug}/` |
| Web admin | Painel por organização; criação/remoção de organizações via `grill:createOrganization` |

## 6. Diferenciais

1. **White-label real** em 3 plataformas (PWA, Android, Windows) com marca, cores e vídeo de login por cliente.
2. **Offline-first no desktop** com sincronização e resolução de conflitos.
3. **Preço de entrada baixo e simples** (um plano, R$ 70/mês, tudo incluso).
4. **Pix Mercado Pago embutido** na própria assinatura, sem contrato.
5. **Ecossistema integrado** (mesmo backend/identidade do BarberFlow, FitFlow, Sentinela) com possibilidade de cross-sell.
6. Atualização automática do desktop sem intervenção do cliente.

## 7. Pontos fracos / riscos para a análise

- **Oferta com um único plano**: sem escada de upgrade (diferente do FitFlow, com 4 planos + add-ons); ticket médio baixo e sem expansão de receita.
- **Premium fantasma**: R$ 99,90 no backend, sem entrega diferenciada; risco de confusão se exposto.
- **Sem limites nem segmentação**: um restaurante pequeno e uma rede pagam o mesmo.
- **Ausência de módulos esperados no mercado** (a confirmar, não identificados no código): emissão fiscal (NFC-e/SAT), TEF/maquininha integrada, integração iFood, cardápio digital via QR Code para o cliente, comanda eletrônica por celular do garçom com tela de cozinha (KDS), WhatsApp automático.
- **Cliente em produção não comprovado** (`teste_app`): sem dados de retenção, churn, NPS ou volume de vendas processado.
- **Infraestrutura**: VPS de 1 vCPU/2 GB compartilhada com outros produtos; estabilidade 72h e backup externo ainda pendentes.
- **Consistência de configuração**: `config.json` do `braga` aponta para IP/HTTP (`167.172.136.42:4000`) enquanto `bragas` usa `https://api.fgaos.com.br`; padronizar antes de entregar clientes.
- **Preço no cliente**: preços ficam em `SharedPreferences` com padrão fixo; o valor cobrado é o do backend. Alterar preço exige mexer em dois lugares.
- Estado de plano no Flutter sempre `pdvOnly` (hard-coded), o que impede ativar Premium sem alteração de código.

## 8. Pontos a decidir antes da análise (faltam no repositório)

- [ ] Existe Premium? Quais recursos o diferenciam do Básico (ex.: delivery, estoque, relatórios avançados, multi-loja)?
- [ ] Setup/implantação, fidelidade, trial e política de cancelamento.
- [ ] Taxas do Mercado Pago (Pix) e quem absorve.
- [ ] Custo mensal de infraestrutura por cliente e margem.
- [ ] Concorrentes de referência (ex.: Consumer, Saipos, Goomer, Anota AI, Colibri) e posicionamento de preço — nenhuma análise de mercado no repositório.
- [ ] Métricas reais de clientes ativos, mesas/dia, ticket, churn.
- [ ] Fiscal (NFC-e) e TEF: roadmap ou fora de escopo?
- [ ] Impressoras e hardware homologados.
- [ ] SLA de suporte prometido.
- [ ] Roadmap público (iOS, KDS, QR Code de mesa, integrações de delivery).

## 9. Fontes no código

- Planos/valores/cobrança: `servidor/src/routes/grill_routes.js` (`GRILL_PLAN_AMOUNT`, `grill_billing:*`), `servidor/src/billing_helpers.js`.
- Rotas liberadas e preços padrão: `frontend/lib/features/grillflow/presentation/grillflow_plans_provider.dart`.
- Tela de assinatura: `frontend/lib/features/grillflow/presentation/grillflow_plans_screen.dart`.
- Funcionalidades: `frontend/lib/features/grillflow/presentation/` (telas e providers).
- Desktop e offline: `grillflow-csharp/` (README, `GrillFlow.Offline`).
- Clientes white-label: `frontend/clients/{braga,bragas}/config.json`, `_template_grillflow`.
