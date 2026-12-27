# ImobGrowth Web (app do corretor em Next.js)

Código: `pagina/app/painel/`, `pagina/components/imobgrowth/app/`, `pagina/lib/imob-app/`. Usa a mesma API do app Flutter (`imob:*`).

## Colocar um cliente no ar

1. Triforce › ImobGrowth › Clientes: preencher **Domínio do app** (diferente do domínio do site).
2. Vercel, projeto da `pagina`: adicionar o mesmo domínio.
3. DNS: CNAME do domínio para a Vercel.

A raiz do domínio abre `/painel` com nome, logo, cor e tema do cliente, e só aceita contas dele.
Não use um `<slug>.fgaos.com.br` que já aponte para outro produto.

## Painel no domínio do site

Cliente com **Domínio** do site e site ativo já tem o painel em `www.<domínio do site>/app`, com a marca dele e só para as contas dele, sem DNS nem cadastro extra. Em `pagina/proxy.ts`, `/app` mostra o `/painel`, e os links `/painel/...` redirecionam para `/app/...`.

## Domínio da plataforma

`imobgrowthos.com.br` aponta direto para o projeto Vercel da `pagina/`; o encaminhamento fica em `pagina/proxy.ts` (landing na raiz, `/painel`, `/gestao`, `/imoveis/<slug>`, `robots.txt` e `sitemap.xml` próprios).

1. Vercel (projeto `sites-three-beta`): `www.imobgrowthos.com.br` é o principal e `imobgrowthos.com.br` redireciona para ele (configurado).
2. Registro.br, DNS em modo avançado: `A` da raiz e `CNAME` do `www` com os valores da Vercel.
3. Resend (adiado; até lá `IMOB_EMAIL_FROM` fica vazio): adicionar o domínio, criar os registros pedidos e um `TXT _dmarc` com `v=DMARC1; p=none`. Depois de verificado, preencher `IMOB_EMAIL_FROM` no `.env` da VPS e reiniciar a API.

Pendente, só depois de o domínio abrir: redirecionar `imobgrowth.fgaos.com.br/*` (menos `/api`, `/auth`, `/uploads` e `/flutter_service_worker.js`) e `sites.fgaos.com.br/imoveis/*` para ele, em `scripts/ci/unified-vercel.mjs`.

## Sem domínio de cliente

`imobgrowthos.com.br/painel` mostra a marca ImobGrowth; é para onde vão o “Entrar” da landing e o antigo `/app`. Em desenvolvimento, `IMOB_DEV_APP_SLUG=<slug>` simula o domínio de um cliente.

## Ordem de publicação

Primeiro `servidor/` (coluna `app_domain`, sessões por aparelho, `imob:draftReply`), depois `pagina/`.

## Web só em Next.js

O Flutter do ImobGrowth é só APK; `deploy-unified-vercel.yml` não compila mais a versão web. No host `imobgrowth.fgaos.com.br` (`scripts/ci/unified-vercel.mjs`):

- `/` e as páginas da landing, `/painel`, `/gestao` e `/imoveis` vêm da `pagina/`.
- `/app` redireciona para `/painel`; links `/#/...` e o PWA antigo também acabam lá.
- O service worker do Flutter que ficou instalado é substituído por um que se remove.

Publicar na ordem `servidor/`, `pagina/` e só então rodar `deploy-unified-vercel.yml`.

## Funil editável

O gestor edita as etapas em Atendimentos (web). Distribua o APK novo antes: o antigo não mostra no funil os leads de etapas novas.
Publicar na ordem `servidor/`, `pagina/`, APK.

## Painel interno (gestão)

Porte em fases do painel do Triforce › ImobGrowth para Next.js: `pagina/app/gestao/`, `pagina/components/gestao/`, `pagina/lib/gestao/`. Usa os handlers `alinhamento:*` e `imob:*` existentes. O mesmo código atende o ChefGrowth (`chefgrowth.fgaos.com.br/gestao`; local: `chefgrowth.localhost:3000/gestao`): o que muda por produto está em `pagina/lib/gestao/product.ts`.

Endereço: `imobgrowthos.com.br/gestao` (encaminhamento em `pagina/proxy.ts`).

Pronto: fase 1 (login, menu, PWA, Visão geral), fase 2 (clientes, usuários, suporte, sites, app e logs de erro), fase 3 (financeiro: visão geral, custos, investimentos, estoque e precificação), fase 4 (planejamento: tarefas, funil de vendas, extração no Google Maps e relatórios), fase 5 (banco de dados), fase 6 (mapeamento: visão, mercado, concorrentes, nichos, dores e personas), fase 7 (posicionamento: visão, marca, manuais e oferta), fase 8 (infraestrutura: 5 camadas, mapa de conexões e banco de módulos) e fase 9 (Odisseia, estratégia, mapa mental e copiloto Imob IA). Todas as fases do plano estão escritas.

Depois dessas, as fases 10 a 15 portaram: texto próprio no login, imóveis de um cliente, filtro por organização nos logs de erro, leads do Maps em um mercado, tarefas completas, funil de prospecção, “Dados do negócio”, prompts e importações por IA (Precificação, “Sobre o app”, Mapeamento e Posicionamento), dossiê e veredito, gráficos, mapa do nicho editável, identidade visual do app e os prompts de logo e vídeo, detalhes da oferta (perguntas para IA, Metas e AI-First) e as exportações (texto, Markdown, JSON e PDF pela impressão do navegador, com formatação mais simples que a do app antigo).

As fases 16 e 17 portaram: prompts e importações por IA das camadas, das conexões e do banco de módulos, os dois mapas desenhados (ciclo entre camadas e ligações entre peças, com jornadas), o catálogo de ferramentas e servidores com planos e custo por módulo, a Odisseia desenhada com prompt, importação e exportação, a geração e atualização do mapa mental a partir da infraestrutura e o copiloto completo (botão flutuante, anexos, pesquisa na web, modo profundo e limpar conversa, que apaga a conversa de todos os papéis do mentor).

O tema (Claro, Escuro ou Automático) fica no menu de perfil › Configurações e vale só para a gestão, neste navegador. A Imob IA abre apenas pelo botão flutuante.

Continua só no Triforce (Flutter): o Design System das aplicações (tela Marca). A tela Recursos › Site não foi portada porque só existe nas infraestruturas com app GrillFlow. A resposta do copiloto aparece inteira no fim, sem o texto chegando aos poucos, e os anexos somados vão até 7 MB. O prompt do copiloto está copiado em `pagina/lib/gestao/copilot-prompt.ts` e precisa acompanhar o do Flutter, assim como os prompts em `pagina/lib/gestao/prompts/`.
