---
name: fgaos-vps-mcp
description: Usar o MCP fgaos-vps para executar comandos, ler/escrever arquivos, consultar banco, logs e reiniciar serviços na VPS do FlowOS. Use sempre que precisar diagnosticar produção, deploy manual, SQL na VPS, pm2, docker ou arquivos em /root/servidor_tcp.
---

# FGAOS VPS MCP v2

O servidor MCP `fgaos-vps` conecta o Cursor à VPS de produção via HTTPS (porta 443), sem precisar de SSH.

## Configuração (já no projeto)

- **Config Cursor:** `.cursor/mcp.json`
- **Ponte local:** `.cursor/scripts/mcp-fgaos-vps.sh` → `servidor/scripts/admin/mcp-bridge.js`
- **Servidor remoto:** `https://api.fgaos.com.br/mcp` (código em `servidor/src/mcp_server.js`)
- **Token:** `MCP_SECRET_TOKEN` em `servidor/.env` (mesmo valor da VPS)

### Ativar no Cursor

1. Confirme que `servidor/.env` tem `MCP_SECRET_TOKEN` preenchido
2. Reinicie o Cursor (ou **Developer: Reload Window**)
3. Vá em **Settings → Tools & MCP** e verifique `fgaos-vps` como **Connected**

## Fluxo recomendado (v2)

| Situação | Ferramenta |
|---|---|
| API com erro / mutation 404 | `fitflow_api_status` → deploy via **GitHub Actions** → `fitflow_refresh_api` |
| Consultar membros/eventos FitFlow | `fitflow_db_query` |
| Aplicar patch versionado | `fitflow_list_admin_scripts` → `fitflow_run_admin_script` com `confirm: true` |
| Migration SQL versionada | `fitflow_apply_sql` com `confirm: true` |
| Logs gerais | `vps_get_logs` |
| RAM/disco/PM2 | `vps_health` |
| Auditoria de ações | `fitflow_audit_tail` |

**Evitar:** `vps_run_command` com base64, `vps_write_file` em rotas de produção.

## Ferramentas FitFlow (preferidas)

| Ferramenta | Uso |
|---|---|
| `fitflow_api_status` | PM2 + HTTP local + últimos erros da API |
| `fitflow_restart_api` | Reinicia só `pm2 restart server` (com auditoria) |
| `fitflow_refresh_api` | `npm install --omit=dev` + restart (pós-deploy CI) |
| `fitflow_list_admin_scripts` | Lista scripts/SQL permitidos em `scripts/admin/` |
| `fitflow_run_admin_script` | Executa script Node da whitelist (`confirm: true`) |
| `fitflow_apply_sql` | Executa `.sql` da whitelist no Postgres (`confirm: true`) |
| `fitflow_db_query` | SELECT no `db_fitflow` |
| `fitflow_audit_tail` | Últimas ações registradas pelo MCP |

Scripts na whitelist (editar em `servidor/src/mcp_fitflow_tools.js`):
- `patch_members_list.js`, `patch_partnership_*.cjs`, `patch_member_username.cjs`
- `migrate_imeis_to_traccar.js`
- SQL: `migrate_opem_members.sql`, `cleanup_opem_john_members.sql`

## Ferramentas genéricas (legado)

| Ferramenta | Uso |
|---|---|
| `vps_run_command` | Shell livre (último recurso; gera auditoria) |
| `vps_read_file` | Leitura restrita a `/root/servidor_tcp`, logs PM2, nginx |
| `vps_write_file` | Escrita só em `scripts/admin/` e `logs/` |
| `vps_list_dir` | Listar diretório |
| `vps_get_logs` | Logs PM2, Nginx, Traccar, backup |
| `vps_health` | RAM, disco, Docker, PM2, Fail2Ban |
| `vps_restart_service` | Reiniciar `api`, `traccar`, `postgres`, `nginx` |
| `vps_db_query` | SELECT no banco guardian (legado) |
| `vps_disk_cleanup` | Limpar cache PM2, Docker prune, apt autoremove |

## Deploy padrão

1. Commit + push na `main` (paths `servidor/**`)
2. GitHub Actions faz rsync para `/root/servidor_tcp/`
3. Na VPS: `fitflow_refresh_api` (ou o workflow já reinicia)

Use MCP para diagnóstico e patches emergenciais via scripts versionados.

## SQL no Postgres

```bash
# FitFlow (preferido)
fitflow_db_query: SELECT ...

# Guardian (legado)
vps_db_query: SELECT ...
```

Mutações SQL: `fitflow_apply_sql` com arquivo versionado em `scripts/admin/`.

## Regras importantes

1. **Deploy padrão:** push na `main` → GitHub Actions
2. **Scripts destrutivos:** exigem `confirm: true`
3. **Auditoria:** `/root/servidor_tcp/logs/mcp-audit.log`
4. **Nunca** commite o `MCP_SECRET_TOKEN`

## Troubleshooting

| Problema | Solução |
|---|---|
| MCP desconectado | Verificar token no `.env` e reiniciar Cursor |
| Ferramenta 404 | Deploy do `mcp_server.js` na VPS + `fitflow_refresh_api` |
| Script não permitido | Adicionar à whitelist em `mcp_fitflow_tools.js` e fazer deploy |
