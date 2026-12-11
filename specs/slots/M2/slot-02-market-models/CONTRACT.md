# Contrato Técnico: Slot 02 - Modelos Dart de Mercado e Nichos
- **Milestone:** M2
- **Responsável:** Arquiteto

## 1. Classes e Modelos (`frontend/lib/features/alinhamento/data/business_market.dart`)
- `MarketSectorStat { String value; String label; }`
- `MarketValueChainStage { String key; String title; List<String> items; }`
- `MarketValueLossItem { String title; String businessEffect; String aiInvestigation; }`
- `MarketStakeholderItem { String role; String perception; }`
- `MarketOperationStep { String code; String title; String description; }`
- `MarketNicheOpportunity { String thesis; List<MarketValueLossItem> valueLosses; List<MarketStakeholderItem> stakeholders; }`
- `MarketNicheSolution { List<MarketOperationStep> operationSteps; String startWithCut; String trackResult; List<String> firstConversationQuestions; }`
- `MarketNicheAccount { double monthlyOpportunities; double conversionImprovementPercent; double contributionMarginPerSale; String implementationDescription; String recurrenceDescription; double get additionalSalesPerMonth; double get additionalContributionPerMonth; }`
- `MarketNiche { String id; String name; String description; MarketNicheOpportunity opportunity; MarketNicheSolution solution; MarketNicheAccount account; }`
- `MarketStructuredData`: parser e serializador unificado para `details`.
