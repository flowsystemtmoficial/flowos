# Página de Agendamento — Barbearia (dark premium, preto + dourado)

Landing de agendamento em página única, visual only (nada é salvo ainda), com movimento suave: Framer Motion nas entradas/hover, efeitos estilo Aceternity (spotlight, glow, borda animada) e Lenis para scroll suavizado.

## Estrutura da página (rota `/`)

1. **Nav minimalista** — nome da barbearia + link "Agendar" que rola até o formulário.
2. **Hero** — título grande em serif dourada, subtítulo curto, um único CTA "Agendar horário", imagem de barbearia escura gerada por IA com spotlight animado e grão suave.
3. **Serviços e preços** — cards com borda dourada animada no hover (corte, barba, combo, degradê, sobrancelha, pigmentação) com duração e preço.
4. **Barbeiros / equipe** — 3 barbeiros com retrato gerado, especialidade e efeito de card 3D no hover.
5. **Agendamento** — bloco central: escolha de serviço, barbeiro, calendário (shadcn Datepicker), grade de horários em chips, nome/telefone/observação. Ao enviar, mostra um resumo animado e um toast de confirmação (sem backend).
6. **Depoimentos** — 3 depoimentos em cards com aparição em cascata no scroll.
7. **Localização e horários** — endereço, horário de funcionamento, contato e faixa de rodapé enxuta.

## Detalhes técnicos

- Instalar `motion` (Framer Motion), `@studio-freight/lenis` (via `lenis`) e `@tabler/icons-react` se necessário para os padrões Aceternity.
- Componentes Aceternity escritos à mão em `src/components/ui/aceternity/`: `spotlight.tsx`, `moving-border.tsx`, `card-3d.tsx`, `text-generate-effect.tsx` (Aceternity é copy-paste, não pacote npm).
- Lenis inicializado em um componente cliente (`SmoothScroll`) montado dentro de `__root.tsx`, só no browser, com cleanup no unmount e respeito a `prefers-reduced-motion`.
- Tokens do tema em `src/styles.css`: fundo quase preto, dourado (`--primary`), gradientes e sombras douradas, radius levemente reduzido. Sem classes de cor fixas nos componentes.
- Tipografia: display serif (Playfair Display) para títulos + sans (Inter Tight/Manrope) para texto, carregada via `<link>` no head da rota raiz.
- Estado do formulário com `react-hook-form` + `zod`, apenas em memória; horários ocupados simulados por uma lista fixa.
- SEO: `head()` na rota `/` com título, descrição, og/twitter próprios da barbearia; H1 único; `alt` nas imagens; `loading="lazy"` fora do hero.
- Seções em `src/components/booking/` para manter a rota enxuta.

Quando quiser salvar agendamentos de verdade (com bloqueio de horários), habilito o Lovable Cloud depois.