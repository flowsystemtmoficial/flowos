---
name: flowos-ui-guidelines
description: Diretrizes de design de interface e UI/UX específicas do ecossistema FlowOS (Sentinela GPS, BarberFlow, GrillFlow, FitFlow, AutoFlow e Triforce). Use sempre que for criar ou alterar telas, widgets e componentes visuais.
---

# FlowOS UI Guidelines — Design System Multi-Tenant

O FlowOS hospeda múltiplos produtos especializados compartilhando uma mesma base Flutter ultra-otimizada.

---

## 🎨 Paleta de Cores e Identidade por Flavor

| Flavor | Produto | Cor Primária Neon | Cor Secundária / Destaque | Estilo / Vibe |
| :--- | :--- | :--- | :--- | :--- |
| **`tracker`** | **Sentinela GPS** | `Color(0xFF00E5FF)` (Ciano Neon) | `Color(0xFF00B0FF)` (Azul Elétrico) | Cyberpunk, telemetria noturna, alta densidade |
| **`barber`** | **BarberFlow** | `Color(0xFF8B5CF6)` (Roxo Neon) | `Color(0xFFA78BFA)` (Lilás Glow) | Premium, barbearia clássica, estética VIP |
| **`grill`** | **GrillFlow** | `Color(0xFFFF5722)` (Laranja Brasa) | `Color(0xFFFF9800)` (Amber Glow) | Fogo, calor de churrascaria, apetite visual |
| **`fitflow`** | **FitFlow** | `Color(0xFF00E676)` (Verde Neon) | `Color(0xFFFFD600)` (Amarelo Atlético) | Energia, superação, alta intensidade, esporte |
| **`autoflow`** | **AutoFlow** | `Color(0xFF2979FF)` (Azul Metálico) | `Color(0xFF90CAF9)` (Aço Escovado) | Automotivo, precisão mecânica, tecnologia |
| **`admin` / `flowos`** | **Triforce / Admin** | `Color(0xFFFFB300)` (Dourado IA) | `Color(0xFF00E5FF)` (Ciano) | Comando executivo, dados estratégicos, holding |

---

## 💎 Regras Globais de Glassmorphism & Contraste

1. **Uso Obrigatório de `GlassContainer`**:
   - Prefira sempre o widget unificado `GlassContainer` em vez de criar `ClipRRect + BackdropFilter` manualmente.
   - Configure fundos opacos e sólidos na Web móvel (`mobileWebBgColor`) para evitar queda de FPS.
   - Use fundos translúcidos elegantes no mobile nativo (`nativeBgColor`).
2. **Tema Dark Base**:
   - O fundo padrão do sistema é `Color(0xFF0A0B0E)` ou `Color(0xFF0F1115)`.
   - Elementos sobre o mapa de satélite/híbrido nunca devem ter baixa opacidade: use no mínimo `95%` de opacidade para garantir leitura sob a luz do sol.
3. **Empty States Obrigatórios**:
   - Toda lista ou grid vazia DEVE ter ilustração ou ícone temático, texto explicativo e botão de ação primária (ex: *"Cadastrar Primeiro Cliente"*).
4. **Padrão de AppBar / Headers**:
   - Telas secundárias devem usar `FlowAppBarTitle` com o ícone no gradiente do flavor ativo e botão de voltar reativo (`context.pop()`).
   - Telas principais usam `FlowHeader` integrado aos atalhos rápidos do usuário.
