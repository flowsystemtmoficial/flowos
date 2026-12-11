# Sumário do Milestone M2 — Mercados Triforce: Tela Dedicada, Nichos & Otimização de Performance

## 🟩 Status Geral
- **Gate 1 (Contratos & Territórios):** APROVADO
- **Gate 2 (Zoning & Clean-Room):** APROVADO em todas as 3 Waves (`slot-01-market-backend`, `slot-02-market-models`, `slot-03-market-niche-ui`)
- **Smoke Tests & Análise:** APROVADOS (100% de testes unitários Node e Flutter passando, zero warnings)

## ⚡ Diagnóstico e Resolução do Tempo de Carga
1. **Desacoplamento do `BusinessScreen` (Gargalo Principal)**: Ao abrir Mercados (`aba=8`), a tela principal aguardava `businessProvider` (`alinhamento:listBusiness` — 12 queries paralelas de todo o ecossistema de IA). Agora, `aba=8` renderiza `BusinessMarkets()` diretamente no frame 1, sem bloquear na query global.
2. **Subquery Indexada no Backend (`market-service.js`)**: `infrastructure_count` agora é calculado diretamente no banco via subquery indexada e `niche_count` é retornado pré-computado, evitando `filter` O(N*M) em memória.
3. **Cache Inteligente no Riverpod (`business_market.dart`)**: `businessMarketsProvider` mantido como `FutureProvider` estável (sem `autoDispose`), garantindo carregamento instantâneo (0ms) na navegação entre abas e modais sem requisições redundantes de rede.
4. **Parsing Otimizado Sob Demanda (`skipNiches: true`)**: Na listagem e nos cards minimalistas, apenas os indicadores rápidos do setor são decodificados, adiando a decodificação de JSONs pesados de nichos para a abertura da `MarketDetailScreen`.
5. **Eliminação de Polling Redundante**: Remoção do timer de 15s que forçava invalidation cíclica desnecessária da tela.

## 📋 Slots Entregues
| Wave | Slot | Escopo | Arquivos | Status |
| :--- | :--- | :--- | :--- | :--- |
| Wave 1 | `slot-01-market-backend` | Subquery indexada de vínculos, retorno direto de `infrastructure_count` e contagem otimizada de nichos | `servidor/src/business/market-service.js`, `servidor/tests/business-markets-niches.test.js` | `APPROVED` |
| Wave 2 | `slot-02-market-models` | Cache estável Riverpod, parser seletivo `skipNiches` e contagem O(1) de nichos em `MarketStructuredData` | `frontend/lib/features/alinhamento/data/business_market.dart` | `APPROVED` |
| Wave 3 | `slot-03-market-niche-ui` | Desacoplamento da listagem, cards com `skipNiches: true`, soma O(1) de nichos e remoção de polling | `frontend/lib/features/alinhamento/presentation/business_markets.dart`, `frontend/lib/features/alinhamento/presentation/business_market_card.dart`, `frontend/test/business_markets_test.dart` | `APPROVED` |
| Reconciliação | `integrador` | Desbloqueio imediato da aba de Mercados sem aguardar query global de 12 tabelas | `frontend/lib/features/alinhamento/presentation/business_screen.dart` | `APPROVED` |
