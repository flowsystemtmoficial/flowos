# FlowOS — Backend (Node.js)

> API REST do ecossistema FlowOS. Serve BarberFlow, SentinelaGPS, GrillFlow, FitFlow e o Admin.

---

## 🏗️ Estruturasdsdsdsds

```
servidor/
├── src/
│   ├── server.js              → Entrypoint (Express + registro de rotas)
│   ├── db.js                  → Pool PostgreSQL global (auth_users, gt_*)
│   ├── db_barber.js           → Pool BarberFlow
│   ├── db_fitflow.js          → Pool FitFlow
│   ├── db_grill.js            → Pool GrillFlow
│   ├── auth.js                → Autenticação JWT
│   ├── convex_emu.js          → Emulador de Actions (Convex → PostgreSQL)
│   ├── mercadopago.js         → Integração Mercado Pago
│   ├── email.js               → Envio de emails (Resend)
│   ├── marketing.js           → Automações de marketing
│   ├── traccar_webhook.js     → Recebe posições GPS do Traccar
│   ├── traccar_commands.js    → Envia comandos via API do Traccar
│   └── routes/
│       ├── barber_routes.js   → Rotas do BarberFlow/AgendaOS
│       ├── tracker_routes.js  → Rotas do SentinelaGPS
│       ├── fitflow_routes.js  → Rotas do FitFlow
│       ├── grill_routes.js    → Rotas do GrillFlow
│       ├── billing_routes.js  → Rotas de cobrança/assinatura
│       └── convex_emu_core.js → Roteador central do emulador Convex
├── prisma/                    → Schemas SQL por produto
│   ├── barberflow/
│   ├── fitflow/
│   ├── grillflow/
│   └── guardian/
├── scripts/
│   ├── setup/                 → Provisionamento da VPS (ver README interno)
│   ├── admin/                 → Utilitários administrativos
│   ├── diagnostics/           → Consultas de debug ao banco
│   └── migrations/            → Migrações SQL avulsas (.cjs)
├── traccar/                   → Configuração do servidor Traccar
└── nginx/                     → Configuração do Nginx (proxy reverso)
```

---

## 🚀 Rodar Localmente

```bash
cd servidor
cp .env.example .env          # preencher variáveis
npm install
node src/server.js
```

---

## 🌐 Variáveis de Ambiente

Ver `.env.example` para lista completa. As principais:

| Variável | Descrição |
|---|---|
| `DATABASE_URL` | Connection string PostgreSQL |
| `JWT_SECRET` | Segredo para assinar tokens JWT |
| `FIREBASE_*` | Credenciais Firebase (FCM push notifications) |
| `MERCADOPAGO_ACCESS_TOKEN` | Token da API do Mercado Pago |
| `TRACCAR_URL` / `TRACCAR_USER` / `TRACCAR_PASS` | Acesso à API do Traccar |
| `RESEND_API_KEY` | API de envio de email |

---

## 🖥️ Deploy na VPS

O deploy é **automático** via GitHub Actions (`deploy-server.yml`) ao fazer push na branch `main`. **Nunca** fazer deploy manual via SSH.

Para provisionamento inicial da VPS:
```bash
cd scripts/setup
chmod +x 00_master_setup.sh
./00_master_setup.sh
```

---

## 🔑 Multi-tenancy

O app que está fazendo a requisição é identificado pelo header:
```
X-App-Flavor: flowos | tracker | barber | grillflow | fitflow
```

- `flowos` → bypass de Admin (acesso irrestrito)
- `tracker` → filtrado por JWT de cliente (SentinelaGPS)
- Demais → validação por organização (multi-tenant)
