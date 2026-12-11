# Contrato Técnico: Slot 03 - UI Minimalista em 3 Colunas, Tela Dedicada do Mercado e Painel Lateral de Nicho
- **Milestone:** M2
- **Responsável:** Arquiteto

## 1. Componentes Visuais e Assinaturas
- `frontend/lib/features/alinhamento/presentation/business_markets.dart`:
  - Grid responsivo em **3 colunas** (`width >= 1080 ? 3 : (width >= 700 ? 2 : 1)`) com espaçamento harmônico e barra de ferramentas superior.
- `frontend/lib/features/alinhamento/presentation/business_market_card.dart`:
  - Card minimalista com header, badge `X nicho(s)`, D.D.R.A compacto, preview de indicadores do setor, trilha da jornada, chips de nichos e botão de ação principal **`Visualizar Mercado`** (`openMarketDetailScreen`).
  - `openMarketDetailScreen(BuildContext context, {required CompanyRow market, required List<CompanyRow> infrastructures, required List<CompanyRow> links, int? initialNicheIndex, int initialTabIndex = 0})`: abre a Tela Dedicada do Mercado.
- `frontend/lib/features/alinhamento/presentation/market_niche_view.dart`:
  - `MarketNichePlaybookPanel`: componente reutilizável do Playbook do Nicho (3 abas: `Oportunidade`, `Solução`, `A conta`) que funciona tanto acoplado na **gaveta lateral direita** da Tela Dedicada do Mercado quanto em modal standalone (`showMarketNicheEditorModal`) usado pelo `MarketEditor`.
- `frontend/lib/features/alinhamento/presentation/market_editor.dart`:
  - Formulário de criação/edição de mercado com Contexto do Setor, Jornada 5 etapas e Nichos.
