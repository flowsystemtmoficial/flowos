# Página de Evento de Jiu-Jitsu — Landing Cinematográfica

Uma landing page única (rota `/`) para um campeonato de jiu-jitsu, com scroll suave (Lenis), animações Framer Motion e componentes no estilo Aceternity UI.

## Direção visual

Estética "tatame à noite": fundo preto profundo, grafite, e um acento em vermelho-sangue/dourado faixa-preta. Tipografia condensada e pesada para títulos (impacto de cartaz de luta), sans neutra para texto. Textura sutil de grão + brilhos radiais.

## Seções

1. **Hero** — nome do evento em letras gigantes com efeito de revelação palavra a palavra, subtítulo com data/local, fundo com "spotlight" animado e grid em perspectiva, contagem regressiva ao vivo, dois CTAs (Inscrever-se / Ver programação).
2. **Faixa marquee** — texto infinito em loop ("GI • NO-GI • ABSOLUTO • KIDS") com velocidade reagindo ao scroll.
3. **Sobre o evento** — texto que se destaca palavra a palavra conforme o scroll + cards com números (atletas, academias, tatames, premiação) com contadores animados.
4. **Categorias** — grid de cards com efeito 3D tilt/spotlight no hover (faixas, gi/no-gi, kids, absoluto).
5. **Programação** — timeline horizontal com scroll travado (sticky) percorrendo os dias/horários.
6. **Atletas em destaque** — carrossel/stack de cards com parallax e brilho animado nas bordas.
7. **Inscrição / Lotes** — tabela de preços com card em destaque e barra de progresso de vagas.
8. **FAQ** — accordion animado.
9. **CTA final + rodapé** — título massivo com parallax, local no mapa (texto/endereço), redes sociais.

## Animações

- Lenis para scroll suave global, integrado ao `useScroll` do Framer Motion.
- Revelações on-scroll (fade + slide + blur) com stagger.
- Parallax em títulos e imagens; sticky-scroll na timeline.
- Spotlight que segue o mouse no hero e nos cards.
- Marquee com velocidade dependente da direção do scroll.
- Micro-interações em botões (magnético/glow) e respeito a `prefers-reduced-motion`.

## Detalhes técnicos

- Instalar `motion` (Framer Motion) e `lenis`.
- Componentes estilo Aceternity (Spotlight, TextGenerateEffect, InfiniteMovingCards, 3D Card, Timeline) escritos à mão em `src/components/ui/*` — a Aceternity é copy-paste, não um pacote.
- Lenis inicializado num provider client-side em `__root.tsx`, sem quebrar SSR.
- Tokens de cor/gradiente/sombra novos em `src/styles.css` (oklch); nada de cores hardcoded nos componentes.
- Conteúdo do evento em um arquivo de dados (`src/data/event.ts`) para edição fácil.
- Imagens geradas (hero de tatame, atletas em ação) importadas como assets.
- `head()` próprio em `src/routes/index.tsx` com título, descrição, og/twitter e JSON-LD de evento.

## Conteúdo

Vou usar dados fictícios coerentes (nome, data, local, lotes). É só me passar os dados reais depois que eu troco.
