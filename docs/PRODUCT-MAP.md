# Mapa do Produto — Ecossistema FlowOS

> Este documento é a fonte única de verdade funcional da Fábrica de Software A360. Ele mapeia os 6 produtos do monorepo, suas personas, fluxos centrais, entrypoints Flutter e rotas de backend.

---

## 🗺️ Visão Geral dos Produtos

| Produto | Flavor / Identificador | Entrypoint Flutter | Público-Alvo | Modelo de Receita |
| :--- | :--- | :--- | :--- | :--- |
| **Sentinela GPS** | `tracker` | `lib/main_tracker.dart` | Frotistas, motoristas e donos de veículos/motos | Mensalidade SaaS recorrente por placa |
| **BarberFlow / Agenda OS** | `barber` | `lib/main_barber.dart` | Barbearias, salões, estúdios de tatuagem e estética | Assinatura mensal + agendamentos online |
| **GrillFlow / Gestão Chef** | `grill` | `lib/main_grillflow.dart` | Hamburguerias, churrascarias e restaurantes | Assinatura PDV + comissão opcional delivery |
| **FitFlow** | `fitflow` | `lib/main_fitflow.dart` | CTs de Crossfit, artes marciais e academias | Mensalidade por plano de aluno ativo |
| **AutoFlow** | `autoflow` | `lib/main_autoflow.dart` | Oficinas mecânicas, auto centers e funilarias | Assinatura por ordem de serviço / box |
| **Triforce Core** | `flowos` / `admin` | `lib/main_alinhamento.dart`<br>`lib/main_cerebro.dart`<br>`lib/main_financeiro.dart` | Gabriel / Sócios, gestão de holdings e empresas | Gestão interna de caixa, IA e operações B2B |

---

## 1. 📡 Sentinela GPS (`tracker`)

### Módulos & Telas Principais
- **Live Tracking (Mapa em Tempo Real)**: Renderização otimizada com Google Maps Web/Mobile, reposicionamento fluido sem travamento de GPU, marcadores customizados por veículo com cache estático.
- **Painel de Telemetria**: Status de ignição (Ligada/Desligada), velocidade, hodômetro, bateria e sinal GPS/GPRS.
- **Histórico de Rotas e Viagens**: Linhas polylines suaves com cantos arredondados (`roundCap`), agrupamento inteligente com fechamento retroativo de viagens após 10 min de inatividade (Modo Sleep).
- **Cerca Virtual & Alertas**: Notificações push (FCM) de saída de perímetro, excesso de velocidade e botão de pânico.
- **Comandos Remotos**: Bloqueio/desbloqueio de combustível via protocolo Traccar (GT06/J16) ou fallback SMS.
- **Faturamento & Cobrança**: Lembretes automáticos de mensalidade (D-10, D-5, D-3, D-1 e vencido) integrados ao WhatsApp.

### Backend (`servidor/src/routes/tracker_routes.js` + TCP Server)
- Servidor TCP ouvindo conexões binárias dos rastreadores GT06/J16 na VPS.
- Sincronização em tempo real das mutations de rastreadores com o Traccar.
- Banco PostGIS para cálculo espacial rápido de coordenadas e distâncias.

---

## 2. 💈 BarberFlow / Agenda OS (`barber`)

### Módulos & Telas Principais
- **Agenda Multivisão**: Visão diária em timeline vertical compacta, visão semanal e mensal com pontos neon de densidade.
- **Agendamento Web Público (`/book/:slug`)**: PWA responsivo onde os clientes finais agendam horários sem precisar baixar aplicativo.
- **Catálogo de Serviços & Combos**: Serviços compostos (ex.: *"Cabelo + Barba"*), cálculo automático de tempo somado e valor total.
- **Gestão de Profissionais & Comissões**: Escala de trabalho por barbeiro, percentuais de comissão e extrato de repasses.
- **Localização de Negócio Dinâmica**: Suporte a termos dinâmicos (`loc.barberText`, `loc.haircutCompleted`), adaptando o app para barbearias, salões ou tatuadores.

### Backend (`servidor/src/routes/barber_routes.js`)
- Isolamento estrito de dados no banco `barberPool` (tabelas `organizations`, `members`, `services`, `categories`).
- Validação multi-tenant via token JWT e verificação de perfil de acesso.

---

## 3. 🥩 GrillFlow / Gestão Chef (`grill`)

### Módulos & Telas Principais
- **PDV Salão (Comandas & Mesas)**: Mapa visual de mesas, abertura rápida de comandas, adição de itens fracionados ou observações de cozinha.
- **Delivery & Balcão**: Fila de pedidos para viagem, integração com motoboys e status de preparo.
- **Cardápio Digital & QR Code**: Atualização em tempo real de produtos, preços e fotos para leitura na mesa.
- **Fechamento de Caixa**: Abertura, sangria, reforço e conferência por forma de pagamento (Pix, Crédito, Débito, Dinheiro).
- **Impressão Térmica**: Envio de tickets para impressoras de rede/USB (cozinha e fechamento).

### Backend (`servidor/src/routes/grill_routes.js`, `grill_pdv_routes.js`)
- Rotas de sincronização de comandas com suporte a resiliência offline.

---

## 4. 🥋 FitFlow (`fitflow`)

### Módulos & Telas Principais
- **Motor Anti-Lobo Mau (Retenção Ativa)**: Algoritmo de identificação de alunos ausentes há mais de 7, 14 ou 21 dias, disparando réguas de resgate no WhatsApp.
- **Check-in & Grade de Aulas**: Reserva de vagas por horário (Box de Crossfit, Tatame, Sala de Musculação).
- **Mural do Aluno & Gamificação**: Histórico de treinos, recordes pessoais (PRs) e pontuação de consistência.
- **Gestão de Planos & Assinaturas**: Planos mensais, trimestrais e anuais com renovação automática.

### Backend (`servidor/src/routes/fitflow_routes.js`, `fitflow_student_events.js`)
- Autenticação e gestão de eventos do aluno integradas ao backend Convex-emulado.

---

## 5. 🚗 AutoFlow (`autoflow`)

### Módulos & Telas Principais
- **Ordens de Serviço (O.S.)**: Entrada de veículo por placa, checklist fotográfico de avarias, diagnóstico e aprovação de orçamento via WhatsApp.
- **Catálogo de Peças & Estoque**: Controle de itens aplicados na O.S., margem de lucro e alerta de reposição.
- **Gestão de Box & Mecânicos**: Distribuição de tarefas na oficina com status de execução.
- **Histórico Veicular**: Prontuário completo de revisões, trocas de óleo e manutenções preventivas.

### Backend (`servidor/src/routes/autoflow_routes.js`)
- Módulo de ordens de serviço, peças e veículos integrado ao banco central.

---

## 6. 🧠 Triforce Core (Inteligência & Gestão Estratégica)

### Módulos & Telas Principais
- **Company Map & Business Leads (`lib/main_alinhamento.dart`)**:
  - Matriz de oportunidades B2B e Canvas de empresas sócias.
  - Funil de diagnóstico e prospecção de parceiros locais.
- **Segundo Cérebro & Mentor IA (`lib/main_cerebro.dart`)**:
  - Garimpo de Materiais Épicos 💎, anotações de ouro (6 Perguntas Estratégicas).
  - Mentor IA (alimentado por Gemini) contextualizado com dados da holding.
- **Planner Financeiro (`lib/main_financeiro.dart`)**:
  - Fluxo de caixa previsto x realizado, Donut de despesas, Timeline 1-31 e quitação de despesas.
- **FGA OS Admin (`lib/main_admin.dart`)**:
  - Command center executivo, gestão de clientes globais, status de servidores e releases de APKs.
