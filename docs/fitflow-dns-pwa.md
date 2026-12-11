# FitFlow — DNS e domínios para subdomínios de CT (PWA)

## DNS no registrador (`fightflowtm.com.br`)

| Tipo | Nome | Valor | Uso |
|------|------|-------|-----|
| `CNAME` | `*` | `cname.vercel-dns.com` | Wildcard — todos os CTs (`lobomauteam.fightflowtm.com.br`, etc.) |
| `CNAME` | `lobomauteam` | `cname.vercel-dns.com` | (Opcional) teste explícito antes do wildcard propagar |

**Apex / www** ficam para a página de vendas (projeto separado).

Se usar Cloudflare: proxy **desligado** (DNS only) nos registros da Vercel.

## Vercel — projeto `fitflow`

1. [Vercel Dashboard](https://vercel.com) → projeto **fitflow**
2. **Settings → Domains → Add**
   - `*.fightflowtm.com.br`
   - `lobomauteam.fightflowtm.com.br` (teste)
3. Aguardar status **Valid** + SSL

## Deploy local (sem GitHub Actions)

No dashboard nativo (`dashboard-csharp/`), abra **FitFlow** e rode a ação **"Build + deploy (Vercel)"** (ou "Deploy rápido (sem rebuild)" se o build web já estiver pronto).

Usa build Flutter local + `vercel deploy --prebuilt` (não consome créditos do GitHub).

Backend (manifest PWA dinâmico): push em `servidor/**` na `main` → GitHub Actions.

## Banco — subdomínio do CT

```sql
SELECT slug, subdomain, name FROM organizations
WHERE subdomain = 'lobomauteam' OR slug = 'lobomauteam';
```

## Validação

```bash
dig lobomauteam.fightflowtm.com.br
curl -sI https://lobomauteam.fightflowtm.com.br/api/fitflow/pwa-manifest
curl -s https://lobomauteam.fightflowtm.com.br/api/fitflow/whitelabel/config?slug=lobomauteam
```

## iPhone (usuário final)

1. Safari → `https://lobomauteam.fightflowtm.com.br`
2. Compartilhar → **Adicionar à Tela de Início**
