# 🎨 FitFlow - Design System Foundations (v1.1)

## Visão Geral do Produto:
O FitFlow é uma plataforma SaaS premium modular desenvolvida para a gestão unificada de espaços fitness híbridos (Artes Marciais e Musculação). A interface deve transmitir tecnologia de ponta, estabilidade corporativa e a energia do esporte de alta performance, utilizando a estética Dark Mode Ultra-Minimalista para não cansar a visão no uso diário.

---

## 1. Identidade de Marca & Nomenclaturas

- **Nome Oficial:** FitFlow (Substitui permanentemente qualquer menção a "FightFlow").
- **Ícone Oficial:** Letra 'F' estilizada em linha contínua neon, integrando a silhueta minimalista de um halter e uma linha de pulso vital.
- **Vocabulário de Interface (UX Copywriting):** O sistema deve conversar com empresários.
  - ❌ **Evitar:** Mestre, CT, Dojo, Tatame (como termos genéricos do sistema).
  - ✅ **Usar:** Gestor, Unidade, Negócio, Modalidades Ativas.

---

## 2. Paleta de Cores (Estética Ultra-Minimalista)

A paleta foi refinada para remover tons de cinza-azulado, adotando pretos profundos e neutros para destacar os dados e as cores de marca.

| Elemento | Cor / Hex / CSS | Uso Principal |
| :--- | :--- | :--- |
| **Fundo Principal** (App Background) | Preto Puro (`#000000`) | Fundo da tela principal, onde não há cards. |
| **Fundo Secundário** (Cards e Sidebar) | Preto Profundo (`#09090B`) | Fundo exclusivo para os blocos de informação e menu lateral. |
| **Bordas** (Separadores e Cards) | Linha Fina (`#1F2937` ou `rgba(255,255,255,0.08)`) | Delimita a sidebar e cria o contorno elegante dos cards. |
| **Cor Primária** (Ação Principal) | Ciano Neon (`#00F0FF`) | Botões principais, links, gráficos positivos. |
| **Cor Secundária** (Alerta/Energia) | Laranja Vibrante (`#FF6B00`) | Alertas, gráficos de inadimplência, notificações. |
| **Texto Principal** | Branco Neve (`#FFFFFF`) | Títulos (Headings) e números de KPIs. |
| **Texto Secundário** | Cinza Prata (`#9CA3AF`) | Legendas, placeholders e textos de apoio. |

---

## 3. Tipografia (Interface e Leitura)

**Títulos (Headings) e Métricas (KPIs):**
- **Fonte:** Montserrat ou Inter (Pesos: Bold / SemiBold).
- **Uso:** "Visão Geral da Unidade", Valores financeiros (ex: R$ 1.920,00).

**Corpo de Texto (UI e Dados):**
- **Fonte:** Inter, Roboto ou SF Pro (Pesos: Regular / Medium).
- **Uso:** Nomes de alunos, menus laterais, textos descritivos.

---

## 4. Componentes de Interface (UI Elements)

### A. Estrutura de Cards e Paineis
Os cards não devem parecer blocos pesados. Eles utilizam o fundo `#09090B` repousando sobre o fundo `#000000`.
- **Obrigatório:** Aplicação de borda finíssima (`1px solid rgba(255, 255, 255, 0.08)`) e cantos arredondados sutis (`border-radius: 12px`). Sem sombras exageradas.

### B. O Switch Modular (O Core do Negócio)
Deve estar obrigatoriamente visível no topo da Dashboard (Header) ou acima dos KPIs.
- **Formato:** Um Toggle/Tabs contendo `[ 🥋 Artes Marciais ]` e `[ 🏋️‍♂️ Musculação ]`. A aba ativa deve ser destacada com um sublinhado ou contorno em **Ciano Neon** (`#00F0FF`).

### C. Botões de Ação (Ex: "Criar novo")
- **Botões de Destaque (Ghost Button):** Para não poluir visualmente a tela, botões grandes na Sidebar devem ter fundo transparente, borda fina Ciano Neon (`1px solid #00F0FF`) e texto Ciano Neon.
- **Interação (Hover):** Ao passar o mouse, o botão preenche totalmente com o fundo Ciano Neon e o texto muda para Preto (`#000000`), criando um efeito visual altamente tecnológico.

---

## 5. Mídia e Telas de Login

- **Background de Entrada:** Vídeo cinemático em câmera lenta, ultra-focado no ambiente escuro (Deep shadows, neon highlights) ou em fluxo de dados abstrato.
- **Regra de Overlay:** Obrigatório o uso de uma camada preta semi-transparente (40% a 50% de opacidade) sobre qualquer vídeo ou imagem de fundo para garantir 100% de legibilidade dos formulários.
