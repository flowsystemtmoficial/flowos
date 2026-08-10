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
