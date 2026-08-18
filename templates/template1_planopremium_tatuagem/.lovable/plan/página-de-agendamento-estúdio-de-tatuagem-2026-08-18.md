# Página de Agendamento — Estúdio de Tatuagem

Uma landing page única de agendamento, visual "dark underground", com scroll suave e animações.

## Visual

- Paleta: fundo `#0A0A0A`, superfícies `#151515`, texto `#E5E5E5`, acento sangue `#C1121F`.
- Tipografia display condensada e forte para títulos, sans neutra para corpo.
- Cantos quase retos, grão/ruído sutil, linhas divisórias finas, brilho vermelho nos CTAs.
- Todas as cores entram como tokens semânticos em `src/styles.css` (sem `text-white`/`bg-black` solto).

## Seções (rota `/`)

1. **Hero + CTA** — título grande, imagem de fundo escura com overlay, um único CTA "Agendar sessão".
2. **Tatuadores** — 3 cards com foto, nome e estilo; efeito de spotlight/hover.
3. **Galeria / Portfólio** — grid de trabalhos com hover em escala e revelação por scroll.
4. **Formulário multi-etapa** — 4 passos: estilo da tattoo → tatuador → data e horário → dados de contato + resumo. Barra de progresso, validação por passo, transição animada entre passos e toast de confirmação no fim (sem backend; nada é salvo).
5. **Rodapé mínimo** — endereço, horário, redes.

## Animações e scroll

- **Lenis** para scroll suave em toda a página.
- **Framer Motion** para: entrada do hero, reveal por scroll nas seções, transições de passo do formulário, hover dos cards.
- Componentes no estilo **Aceternity UI** (recriados localmente, sem dependência externa): spotlight no hero, cards com efeito de brilho seguindo o mouse, texto com reveal em máscara.

## Detalhes técnicos

- Instalar `motion` (Framer Motion) e `lenis`.
- Lenis inicializado num hook `useLenis` montado só no cliente (evita SSR), com `prefers-reduced-motion` respeitado.
- Estado do formulário via `react-hook-form` + `zod`, um schema por passo; calendário via shadcn Calendar; horários como chips selecionáveis.
- Componentes em `src/components/booking/` e `src/components/ui/aceternity/`; página em `src/routes/index.tsx` (substitui o placeholder).
- Imagens (hero, tatuadores, galeria) geradas em `src/assets/`.
- `head()` na rota com título/descrição/og próprios do estúdio.
