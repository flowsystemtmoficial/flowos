---
type: reference
created: 2026-08-04
updated: 2026-08-04
---

# Tech Decisions - Transição Arquitetural FlowOS

## 1. Migração de Banco de Dados e Infraestrutura (VPS)
- **Migração do Convex para PostgreSQL + PostGIS**: Banco de dados centralizado em contêiner Docker (`always-restart`) na VPS `167.172.136.42`.
- **Proteção de Memória**: Criação de 2GB de Swap e `swappiness` ajustado para 10 para prevenção de OOM Killer do Postgres.
- **Emulador Convex (`convex_emu.js`)**: Servidor Express em Node.js rodando no PM2 da VPS (porta 4000) servindo respostas baseadas em consultas Postgres, eliminando Convex Cloud.
- **Remoção do Clerk**: Autenticação migrada 100% para Firebase Auth nos aplicativos clientes.

## 2. Multi-Tenancy e Autorização (Admin vs. Cliente)
- **Cabeçalho `X-App-Flavor`**: 
  - O `ConvexClient` no Flutter envia `X-App-Flavor` (`flowos` para painel Admin, `tracker` para App Cliente).
  - O emulador da VPS checa o cabeçalho: se for `flowos`, libera acesso completo sem filtros (Admin). Se for `tracker`, decodifica o JWT do Firebase no header `Authorization` e filtra veículos/rastreadores apenas para o e-mail do cliente correspondente.

## 3. Gestão de Clientes e Segurança
- **Criação de Clientes com Senha**: 
  - Ao cadastrar cliente no painel Admin, o Flutter inicializa uma instância secundária do Firebase (`Firebase.initializeApp(name: 'Secondary')`) para registrar email e senha no Firebase Auth. O UID gerado é armazenado em `token_identifier` na tabela `gt_clients` do Postgres.
- **Exclusões Seguras (Cascata)**:
  - Exclusão de cliente remove referências nas tabelas vinculadas.
  - Exclusão de rastreador deleta previamente comandos, viagens, histórico e alertas associados para evitar quebras de FK.

## 4. Telemetria e Parser de Comandos (Offline / GPS OFF)
- **Parser de Comandos SMS/GPRS**: Quando o rastreador (ex: Francisco IMEI `867689065672224`) está com `GPS+BD:OFF` e não envia pacotes regulares GPRS, o servidor TCP (`server.js`) intercepta o texto de resposta ao comando `WHERE#`, extrai a latitude/longitude via Regex e força a atualização no Postgres.
