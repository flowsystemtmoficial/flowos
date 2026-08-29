# Churrascaria O Riva — Página Institucional

Landing page única, imersiva e animada para a Churrascaria O Riva (Itapipoca-CE), com Framer Motion (motion), componentes no estilo Aceternity UI e scroll suave com Lenis.

## Identidade visual

- Paleta churrasco/rústica: verde escuro da fachada (tom da lona), vermelho brasa/tijolo, dourado/âmbar de fogo, creme claro para textos. Fundo escuro predominante (modo "brasa à noite").
- Tipografia: display condensada e forte para títulos, sans humanista para corpo.
- Textura sutil de grão/fumaça e brilho de brasa nos fundos.

## Seções da página

1. **Hero cinematográfico** — foto da fachada com parallax, título com efeito de texto revelado letra a letra, brilho tipo spotlight seguindo o mouse, badge "3,9 ★ · 11 avaliações" e CTAs (WhatsApp / Ver no mapa). Indicador de scroll animado.
2. **Faixa infinita (marquee)** — "Picanha · Frango · Costela · Self-service · Pix e Cartão" rolando em loop.
3. **Sobre** — texto institucional com reveal por scroll, imagem do salão em card 3D com tilt, e contadores animados (anos de casa, avaliações, faixa de preço R$40–140).
4. **Galeria** — grade tipo parallax scroll com as fotos enviadas (fachada, salão, mesas cheias, clientes), abertura em lightbox com transição de layout.
5. **Ambiente / Experiência** — cards com efeito spotlight/border-glow: Comer no local, Take away, Entrega sem contato, Ambiente ventilado, Pagamento em Pix/cartão.
6. **Depoimentos** — carrossel animado com as avaliações reais positivas do Google (Celeste Sousa etc.) e nota média.
7. **Horários & Localização** — bloco com horário (09:00 às 23:30), endereço R. Caio Prado, 722 - Centro, Itapipoca - CE, mapa incorporado e botão de rota.
8. **CTA final + Rodapé** — telefone (88) 99993-3484, WhatsApp, Instagram @churrascariaoriva, endereço e direitos.

## Animações

- Lenis para scroll suave global, integrado ao ciclo de animação do Framer Motion.
- Scroll-linked: parallax em imagens, escala/opacidade do hero, barra de progresso no topo, seções que "grudam" (sticky) na galeria.
- Micro-interações: hover magnético nos botões, tilt em cards, contagem numérica animada, reveal escalonado de texto.
- Respeito a `prefers-reduced-motion`.

## Detalhes técnicos

- Rota única em `src/routes/index.tsx` (substitui o placeholder), com `head()` de SEO próprio (título, descrição, og/twitter) e JSON-LD de `Restaurant` com endereço, telefone e horário.
- Dependências novas: `motion` (Framer Motion) e `lenis`. Componentes estilo Aceternity serão implementados à mão em `src/components/ui/*` (aceternity não é pacote npm), usando Tailwind + motion.
- Componentes de seção em `src/components/site/`.
- Tokens de cor/gradientes/sombras adicionados em `src/styles.css` (oklch), sem cores hardcoded nos componentes.
- Fontes carregadas via `<link>` no `__root.tsx`.
- As 6 fotos enviadas e o logo entram como Lovable Assets (CDN), sem binários no repositório; imagens com `alt` descritivo e lazy loading.
- Lenis e efeitos dependentes de `window` inicializados em `useEffect` / client-only para não quebrar o SSR.

## Conteúdo não incluído

Avaliações negativas do Google não serão exibidas; apenas as positivas reais, com a nota média honesta (3,9).
