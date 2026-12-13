# pagina

Landing page da FGA e sites de clientes (Next.js 16 + Prisma + shadcn). Cada site fica em `app/<slug>/`, com componentes em `components/<slug>/`.

## Rodar

```bash
cp .env.example .env.local   # preencha as variáveis
npm install
npm run dev                  # http://localhost:3000
npm run lint
npm run build                # roda prisma generate + next build
```

Esta versão do Next.js tem mudanças que quebram APIs: consulte `node_modules/next/dist/docs/` antes de escrever código (ver `AGENTS.md`). Sem acesso ao banco da VPS, algumas telas caem em "Local Demo Mode".

## Estrutura

- `app/api/*`: rotas de API (cadastro, login, upload, chaves, placar…).
- `proxy.ts`: desativa sites via `api.fgaos.com.br/api/pagina/sites`, reescreve o domínio openitapipoca.com.br e domínios próprios do ImobGrowth.
- `lib/`: banco (`db.ts`), utilitários e integrações.
- `public/`: imagens e vídeos. Comprima antes de adicionar arquivos grandes.

## Deploy

Push em `main` com mudanças em `pagina/**` dispara `deploy-pagina-vercel.yml`.
