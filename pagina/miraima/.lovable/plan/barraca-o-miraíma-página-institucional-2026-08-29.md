# Barraca O Miraíma — Página Institucional

Landing page única (rota `/`), em português, com animações épicas: Framer Motion (Motion for React), componentes no estilo Aceternity UI e scroll suave com Lenis.

## Identidade visual

Baseada na fachada real: amarelo vibrante (placa), vermelho/telha, madeira e preto churrasqueira.

- Fundo escuro carvão com textura de brasa; destaques em amarelo-sol e vermelho-telha
- Tipografia display condensada e impactante (headline) + sans humanista no corpo
- Cantos suaves, brilho quente (glow) nos CTAs, sem gradiente roxo genérico

## Seções (ordem)

1. **Hero** — placa "BARRACA O MIRAÍMA" com animação de acender neon, subtítulo "+28 anos fazendo história", nota 4,4 ★ (797 avaliações), CTAs: WhatsApp delivery e Como chegar. Fundo com spotlight que segue o mouse + partículas de brasa.
2. **Faixa marquee** — "Churrasco • Carne de sol • Baião • Cerveja gelada • Delivery" em loop infinito.
3. **Sobre** — texto institucional (família Miraíma, +28 anos, Praça da Prefeitura, Quiosque Sertão) com reveal por palavra no scroll e foto do ambiente em parallax.
4. **Destaques do cardápio** — cards 3D com tilt e brilho: Mistão, Peixe frito completo, Carne de sol com baião, Picanha na chapa, Cerveja gelada. Faixa de preço 20–40 R$ por pessoa.
5. **Galeria** — grid tipo bento com parallax e zoom no hover usando as fotos enviadas (pratos e ambiente).
6. **Ambiente** — sequência com scroll horizontal/pin mostrando o salão de dia e de noite.
7. **Avaliações** — carrossel infinito de depoimentos reais do Google + nota agregada animada (contador).
8. **Serviços** — Comer no local · Take away · Delivery, com ícones animados.
9. **Visite-nos** — endereço (Av. Anastácio Braga, 200 — São Sebastião, Itapipoca-CE), horário (abre 10:00, fecha 00:00), telefone (88) 99674-3636, Instagram @barracaomiraima, mapa incorporado e botão de rota.
10. **Rodapé** — logo, redes, CTA final de WhatsApp.

## Técnico

- `motion` (Framer Motion) para reveals, stagger, `useScroll`/`useTransform` em parallax e pin
- `lenis` inicializado uma vez no `__root.tsx`, sincronizado com o rAF do Motion; respeita `prefers-reduced-motion`
- Componentes estilo Aceternity recriados localmente em `src/components/ui/*` (spotlight, marquee infinito, cards 3D, texto revelado, background de brasa) — sem dependência externa
- Tokens de cor/fonte definidos em `src/styles.css` (`@theme`), fontes carregadas via `<link>` no `__root.tsx`
- Imagens enviadas publicadas como assets CDN (`lovable-assets`) e importadas por pointer JSON
- SEO: `head()` na rota `/` com título, descrição, og/twitter e JSON-LD `Restaurant` (endereço, telefone, horário, avaliação)
- Sem backend; links de WhatsApp, telefone e Google Maps são externos

## Fora de escopo

Cardápio completo com preços item a item, pedidos online e painel administrativo.
