# Memory Index

## User
- [user] Senior DevOps & Software Architect, Francisco (franciscoassis@gmail.com) → user-preferences.md
- [user] Primary communication language: Portuguese (pt-BR) → user-preferences.md

## Project
- [project] Complete transition from Convex/Clerk to local PostgreSQL + PostGIS Docker container on VPS → tech-decisions.md
- [project] Multi-tenancy using X-App-Flavor header: flowos is Admin bypass, tracker is Client JWT filtered → tech-decisions.md
- [project] Background secondary Firebase App registration for email/password client creation in Admin panel → tech-decisions.md
- [project] Tracker TCP server parses SMS replies for locations when GPS is offline/disabled → tech-decisions.md

## Feedback
- [feedback] NUNCA usar deploy_vps.sh para alterações de backend — perturba o IDE. Usar MCP fgaos-vps diretamente → user-preferences.md

## Reference
- [reference] Backend Node.js: editar com vps_write_file → reiniciar com vps_restart_service (sem rsync/ssh local) → tech-decisions.md
- [reference] Frontend Dart: editar localmente → compilar com flutter build web → fazer deploy do /build/web → tech-decisions.md
- [reference] SQL na VPS: usar `docker exec flowos-postgres psql` — `psql` não está no PATH do shell → tech-decisions.md
- [reference] ecosystem_configs.video_url e logo_url têm precedência absoluta sobre assets locais do Flutter → tech-decisions.md
- [reference] Ao trocar logo de flavor: obrigatório rodar `dart run flutter_launcher_icons -f flutter_launcher_icons-<flavor>.yaml` → tech-decisions.md
- [reference] Splash de vídeo multi-flavor: chave SharedPreferences por flavor + condição no app.dart → tech-decisions.md
- [project] Sincronização em tempo real das mutations de trackers com o Traccar e ciclo de vida do equipamento (estoque, configurado, instalado) → tech-decisions.md
- [reference] Configuração remota do servidor J16 via SMS prioriza IP direto da VPS para evitar falhas silenciosas de DNS → tech-decisions.md
- [project] Integração do FitFlow com a VPS e remoção completa do Clerk para login Convex direto → tech-decisions.md
- [reference] Comandos Prisma na VPS devem ser rodados dentro de /root/servidor_tcp/prisma para usar o pacote local → tech-decisions.md
- [reference] Diretrizes para execução segura de migrações e scripts locais com túnel SSH e dotenv → tech-decisions.md

