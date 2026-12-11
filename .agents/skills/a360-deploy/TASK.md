# Task: /a360:deploy — Roteiro de Publicação

## Etapas de Deploy
1. **Pré-validação (Travas de Segurança)**:
   - Rodar `node scripts/ai-team/cli.js status <M>` e garantir que nenhum slot crítico está quebrado.
2. **Deploy de Backend (VPS)**:
   - Preparar arquivos do hotfix/release.
   - Enviar via `vps_hotfix_bundle` ou `vps_write_file`.
   - Reiniciar serviço com `pm2 restart server` via MCP.
   - Auditar logs com `vps_get_logs`.
3. **Deploy de Frontend (PWA/Web)**:
   - Rodar build: `flutter build web -t lib/main_<flavor>.dart`.
   - Restaurar `web/index.html` e `web/manifest.json` com `git checkout`.
   - Publicar diretório `build/web`.
