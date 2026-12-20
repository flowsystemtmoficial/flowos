---
name: flowos-ui-guidelines
description: Diretrizes de design de interface e UI/UX específicas do ecossistema FlowOS (Sentinela GPS, BarberFlow, GrillFlow, FitFlow, AutoFlow, Triforce e ImobGrowth). Use sempre que for criar ou alterar telas, widgets e componentes visuais.
---

# FlowOS UI Guidelines — Design System Multi-Tenant

O FlowOS hospeda múltiplos produtos especializados compartilhando uma mesma base Flutter ultra-otimizada.

---

## 🎨 Paleta de Cores e Identidade por Flavor

A cor primária vem do código, não desta tabela: use `ref.watch(appConfigProvider).primaryColor`
ou `Theme.of(context).primaryColor`. Nos apps white-label ela muda por cliente
(`PRIMARY_COLOR` no build ou configuração em runtime), então nunca fixe o hex do produto em uma tela.
A tabela mostra o valor padrão de cada flavor.

| Flavor | Produto | Cor Primária Padrão | Cor Secundária / Destaque | Estilo / Vibe |
| :--- | :--- | :--- | :--- | :--- |
| **`tracker`** | **Sentinela GPS** | `Color(0xFF00E5FF)` (Ciano Neon) | `Color(0xFF00B0FF)` (Azul Elétrico) | Cyberpunk, telemetria noturna, alta densidade |
| **`barber`** | **BarberFlow** | `Color(0xFF00F0FF)` (Ciano), por cliente | `Color(0xFF0B0C10)` (Quase preto) | Premium, barbearia clássica, estética VIP |
| **`grillflow`** | **GrillFlow** | `Color(0xFFFF4500)` (Laranja Brasa), por cliente | `Color(0xFFFFB300)` (Amber Glow) | Fogo, calor de churrascaria, apetite visual |
| **`fitflow`** | **FitFlow** | `Color(0xFFFF6D00)` (Laranja), por cliente | `Color(0xFFFF8C00)` (Laranja claro) | Energia, superação, alta intensidade, esporte |
| **`autoflow`** | **AutoFlow** | `Color(0xFF0EA5E9)` (Azul), por cliente | `Color(0xFF0B0C10)` (Quase preto) | Automotivo, precisão mecânica, tecnologia |
| **`flowos`** | **FGA Admin** | `Color(0xFF007788)` (Petróleo) | — | Comando executivo, painel interno |
| **`alinhamento`** | **Triforce** | `Color(0xFF8B5CF6)` (Roxo) | — | Dados estratégicos, planejamento, holding |
| **`imobgrowth`** | **ImobGrowth** | `Color(0xFF0EA5E9)` (Azul), por cliente | — | Imobiliário, app do corretor |

---

## 💎 Regras Globais de Glassmorphism & Contraste

1. **Uso Obrigatório de `GlassContainer`**:
   - Prefira sempre o widget unificado `GlassContainer` em vez de criar `ClipRRect + BackdropFilter` manualmente.
   - Configure fundos opacos e sólidos na Web móvel (`mobileWebBgColor`) para evitar queda de FPS.
   - Use fundos translúcidos elegantes no mobile nativo (`nativeBgColor`).
2. **Tema Dark Base**:
   - O fundo padrão vem de `FlowTheme.backgroundDark` (`core/theme/flow_theme.dart`). Não fixe outro hex.
   - Elementos sobre o mapa de satélite/híbrido nunca devem ter baixa opacidade: use no mínimo `95%` de opacidade para garantir leitura sob a luz do sol.
3. **Empty States Obrigatórios**:
   - Toda lista ou grid vazia DEVE ter ilustração ou ícone temático, texto explicativo e botão de ação primária (ex: *"Cadastrar Primeiro Cliente"*).
4. **Padrão de AppBar / Headers**:
   - Telas secundárias devem usar `FlowAppBarTitle` com o ícone no gradiente do flavor ativo e botão de voltar reativo (`context.pop()`).
   - Telas principais usam `FlowHeader` integrado aos atalhos rápidos do usuário.
