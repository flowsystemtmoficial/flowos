---
name: site-cliente
description: Cria ou altera o site de um cliente na pagina/ (Next.js), do briefing à conferência no navegador. Use sempre que o Gabriel pedir site, landing page, cardápio digital, bio ou página de demonstração para um cliente ou prospect.
---

# Site de cliente

Cada site é uma rota própria em `pagina/app/(sites)/<slug>/`, publicada em `fgaos.com.br/<slug>`.
Site de corretor ou imobiliária é outro produto: vem do ImobGrowth (`app/imoveis/[slug]`) e não usa esta skill.

## 1. Briefing

Reúna antes de escrever código. Pergunte de uma vez só o que faltar:

- Nome do negócio, o que faz, cidade e público.
- O objetivo único da página (WhatsApp, reserva, pedido, aula experimental).
- WhatsApp com DDD, endereço, horário, Instagram.
- Logo, fotos e cores. Preços, planos ou cardápio, se houver.
- É cliente fechado ou demonstração para prospect?

**Nunca invente dado real**: avaliação, depoimento, número de clientes, preço, prêmio ou endereço. O que
faltar fica de fora da página ou marcado como pendência na resposta ao Gabriel. Em demonstração, deixe
claro para ele o que é fictício.

## 2. Slug

- Minúsculas, sem acento. Confira se está livre em `pagina/app/`, em `pagina/app/(sites)/` e em `DEFAULT_SITES`.
- A rota fixa vence `app/[slug]`, que atende as organizações do Agenda OS. Um site com o mesmo slug de uma
  barbearia esconde a página de agendamento dela.

## 3. Arquivos

Use `riva` como referência de organização (dados separados do visual):

| Arquivo | Conteúdo |
|---|---|
| `app/(sites)/<slug>/page.tsx` | Componente de servidor com `metadata` (title, description, openGraph, twitter) |
| `app/(sites)/<slug>/<Nome>ClientPage.tsx` | `"use client"`, monta as seções |
| `components/<slug>/site-data.ts` | Contatos, textos e caminhos de imagem em um lugar só |
| `components/<slug>/*.tsx` | Seções (hero, navbar, rodapé…) |
| `app/globals.css` | Bloco `.theme-<slug>` com as cores. Não altere o tema dos outros sites |
| `public/images/<slug>/` | Imagens. Vídeos em `public/assets/<slug>/` |

- Antes de escrever código Next, consulte `node_modules/next/dist/docs/`: esta versão tem mudanças que quebram APIs.
- As fontes disponíveis já estão em `app/layout.tsx`. Só adicione outra se for essencial, porque ela pesa em todos os sites.
- Para a direção visual, leia `.agents/skills/frontend-design/SKILL.md`. Não copie o visual de outro cliente trocando só as cores.
- Imagem com `next/image`, `alt` descritivo e comprimida antes de entrar no repositório. Há cache de 30 dias
  em `/images` e `/assets`: ao trocar uma imagem, troque também o nome do arquivo.
- WhatsApp sempre por `https://wa.me/55<DDD><número>`, com mensagem pronta quando ajudar a conversão.

## 4. Registro

1. `DEFAULT_SITES` em `servidor/src/routes/pagina_sites_routes.js`: faz o site aparecer na gestão de sites do
   Triforce, onde dá para desligá-lo (por exemplo, por falta de pagamento). Categorias: `fitness`, `food`, `services`.
2. Lista de cards em `pagina/app/page.tsx`, só se o Gabriel quiser o site na vitrine pública da FGA.
3. Domínio próprio exige regra em `pagina/proxy.ts` e configuração na Vercel. Trate como etapa separada e confirme antes.

## 5. Conferência

1. `npm run lint` e `npm run build` em `pagina/`. Não aceite erro novo.
2. Abra `/<slug>` no servidor `pagina` (`.claude/launch.json`) em celular (375 px) e desktop.
3. Confira: sem rolagem horizontal, sem erro no console, imagens carregando, WhatsApp com o número certo,
   telefone e mapa funcionando, título e descrição da aba corretos.
4. Mostre ao Gabriel uma captura de cada tamanho e a lista de pendências do cliente.

## 6. Publicação

Push em `main` publica a página, e o item do passo 4.1 também dispara o deploy da API. Só commite e dê push se o
Gabriel pedir. Depois, confirme com `gh run list` e abra `https://fgaos.com.br/<slug>`.
