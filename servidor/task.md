# Tarefa: Integração Traccar → SentinelaGPS

## Arquivos a Criar/Modificar

- [x] `traccar/traccar.xml` — config do Traccar
- [x] `docker-compose.yml` — orquestra Traccar + Node.js
- [x] `src/traccar_webhook.js` — receptor de posições do Traccar
- [x] `src/traccar_commands.js` — envio de comandos via API do Traccar
- [x] `src/server.js` — refatorado: remove TCP, monta as novas rotas
- [x] `src/convex_emu.js` — ajusta `gt_commands:send` para usar Traccar
- [x] `.env.example` — adiciona variáveis do Traccar
- [x] `scripts/05_setup_traccar.sh` — instala Docker e sobe Traccar na VPS
- [x] `deploy_vps.sh` — atualizado para incluir Traccar no deploy
