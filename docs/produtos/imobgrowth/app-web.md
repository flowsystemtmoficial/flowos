# ImobGrowth Web (app do corretor em Next.js)

Código: `pagina/app/painel/`, `pagina/components/imobgrowth/app/`, `pagina/lib/imob-app/`. Usa a mesma API do app Flutter (`imob:*`).

## Colocar um cliente no ar

1. Triforce › ImobGrowth › Clientes: preencher **Domínio do app** (diferente do domínio do site).
2. Vercel, projeto da `pagina`: adicionar o mesmo domínio.
3. DNS: CNAME do domínio para a Vercel.

A raiz do domínio abre `/painel` com nome, logo, cor e tema do cliente, e só aceita contas dele.
Não use um `<slug>.fgaos.com.br` que já aponte para outro produto.

## Sem domínio de cliente

`/painel` mostra a marca ImobGrowth. Em desenvolvimento, `IMOB_DEV_APP_SLUG=<slug>` simula o domínio de um cliente.

## Ordem de publicação

Primeiro `servidor/` (coluna `app_domain`, sessões por aparelho, `imob:draftReply`), depois `pagina/`.

## Funil editável

O gestor edita as etapas em Atendimentos (web). Distribua o APK novo antes: o antigo não mostra no funil os leads de etapas novas.
Publicar na ordem `servidor/`, `pagina/`, APK.
