# 📖 Caderno de Notas — Diário Digital Intimista

> Aplicação web editorial inspirada na atmosfera e narrativa do filme *Diário de uma Paixão*, concebida para uma experiência intimista onde o autor escreve cartas/páginas diárias pelo smartphone e a leitora acessa para folhear um caderno real, descobrindo uma página por dia.

---

## 🏛️ 1. Arquitetura e Segurança por Chave Dupla

O sistema não possui telas públicas nem cadastros abertos. O acesso é governado por uma porta secreta minimalista:

| Papel | Variável de Ambiente | Valor Padrão Local | Permissões |
|---|---|---|---|
| **Leitora** | `READER_ACCESS_KEY` | `leitora` | Abre a capa do caderno, folheia páginas liberadas (até a data atual no fuso de Fortaleza), marca com coração e alterna dia/noite/música. |
| **Autor** | `AUTHOR_ACCESS_KEY` | `autor` | Acessa o **Estúdio do Autor**, cria novas cartas em menos de 1 minuto, agenda datas futuras, gerencia rascunhos, acompanha status de leitura/curtida e pré-visualiza o Modo Leitura. |

### 🔒 Privacidade e Discrição Rigorosas
- **SEO & Rastreadores Bloqueados:** `<meta name="robots" content="noindex, nofollow" />` e cabeçalhos `robots: { index: false, follow: false, noimageindex: true }`.
- **Identidade Neutra:** Título da aba do navegador fixado como `"Caderno de Notas"`. Nenhum nome próprio ou dado pessoal exposto no código ou em metatags.
- **Botão de Camuflagem Rápida (Cadeado):** Ícone discreto fixo no canto superior direito (`top-4 right-4`). Ao tocar:
  1. Silencia imediatamente qualquer melodia ambiente ativa com fade-out instantâneo;
  2. Limpa os cookies de sessão e o `sessionStorage`;
  3. Redireciona a tela imediatamente para o bloqueio neutro com campo de chave.

---

## 📜 2. Modo Leitura (Mobile-First)

- **Abertura Orgânica:** Capa em linho/couro acolchoado com detalhe pespontado que desdobra ao toque, caindo direto na carta mais recente disponível.
- **Regra de Liberação (Fuso `America/Fortaleza`):** Exibe exclusivamente cartas com `status = 'published'` cuja `publish_date` seja menor ou igual à data de hoje no fuso de Fortaleza (`YYYY-MM-DD`). Cartas futuras permanecem invisíveis até a virada da meia-noite.
- **Folhear Natural:**
  - Suporte a gesto de **swipe horizontal** (arrastar com o polegar para a esquerda ou direita);
  - Botões inferiores discretos ("Anterior" e "Próxima");
  - Contador de páginas ("Página X de Y").
- **Índice Lateral (Drawer):** Acesso rápido a todas as páginas anteriores disponíveis, agrupadas com seus títulos e datas formatadas por extenso.
- **Interação Sutil:** Botão de coração/leitura no rodapé da página. Ao tocar, marca `read_at` e `liked: true` no banco para o autor acompanhar silenciosamente.
- **Modo Dia / Noite:**
  - **Modo Papel (Dia):** Fundo creme envelhecido (`#F5EFE6`), papel da folha (`#FAF6F0`), tinta café escuro (`#2C221E`) e dourado suave (`#9A7B4F`).
  - **Modo Noturno (Noite):** Fundo carvão/sépia fechado (`#12100E`), folha grafite quente (`#1A1715`), tinta clara acolhedora (`#E4DDD3`) para leitura na cama sem cansaço visual.
- **Melodia Ambiente Opcional (Web Audio API):**
  - **Muda por padrão**.
  - Sintetizador puro em tempo real com harmônicos aveludados simulando piano acústico suave e pausas poéticas inspiradas na trilha de Aaron Zigman.

---

## ✍️ 3. Estúdio do Autor (Escrita em < 1 Minuto)

- **Mobile-First Real:** Projetado para o autor abrir no celular, digitar a carta e publicar rapidamente antes de dormir ou durante uma pausa.
- **Campos:**
  - `publish_date`: Seletor de data pré-preenchido com o dia de hoje (permite agendar para amanhã ou dias futuros).
  - `status`: Alternância rápida entre `Publicar` ou `Rascunho`.
  - `title`: Título opcional da carta.
  - `content`: Área generosa preservando quebras de linha e parágrafos literários.
- **Painel de Acompanhamento Silencioso:**
  - Badges visuais: `Publicada` (verde), `Agendada para DD/MM` (âmbar) ou `Rascunho` (cinza).
  - Indicadores exclusivos do autor:
    - 💖 **Curtiu**: Ícone de coração indicando que a leitora amou a página.
    - 👁️ **Lida**: Exibe o timestamp exato (`Lida em 24/11 às 22:15`) ou `Não lida`.
  - Ações: Editar carta existente, Excluir, e botão **"Ver como Leitora"** para testar a experiência real.

---

## 🗄️ 4. Persistência de Dados

- **PostgreSQL (Monorepo FlowOS):**
  - Tabela `entries` com os campos `id`, `title`, `content`, `publish_date`, `status`, `read_at`, `liked`, `created_at`, `updated_at`.
  - Migration registrada em `servidor/scripts/migrations/diario_entries.sql`.
  - Modelo mapeado no Prisma em `pagina/prisma/schema.prisma`.
- **Fallback Local Resiliente:**
  - Em ambientes de desenvolvimento sem PostgreSQL ativo, o repositório (`pagina/lib/entries-db.ts`) persiste os dados automaticamente em `pagina/data/entries.json`, garantindo funcionamento imediato e zero travamentos.

