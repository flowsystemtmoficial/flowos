---
name: fgaos-vps-mcp
description: Usar o MCP fgaos-vps para executar comandos, ler/escrever arquivos, consultar banco, logs e reiniciar serviços na VPS do FlowOS. Use sempre que precisar diagnosticar produção, deploy manual, SQL na VPS, pm2, docker ou arquivos em /root/servidor_tcp.
---

# FGAOS VPS MCP v4 — Segurança máxima + hotfix rápido

HTTPS `:443` → `https://api.fgaos.com.br/mcp` (bridge local stdio).

## Segurança

| Controle | Env / comportamento |
|---|---|
| Token mutação | `MCP_SECRET_TOKEN` — todas as tools |
| Token leitura | `MCP_READONLY_TOKEN` — só tools de diagnóstico |
| Allowlist IP | `MCP_ALLOWED_IPS` — CSV (`201.x.x.x` ou `CIDR`). Vazio = qualquer IP |
| Rate limit | `MCP_RATE_LIMIT_READ` (120), `MCP_RATE_LIMIT_MUTATE` (30) / `MCP_RATE_WINDOW_MS` (60000) |
| Confirm | Mutações exigem `confirm: true` |
| Backup | Escrita/hotfix → `logs/mcp-backups/` |
| Audit | `logs/mcp-audit.log` |

O `mcp-bridge.js` usa `MCP_READONLY_TOKEN` nas ferramentas de diagnóstico, se ele estiver no `servidor/.env` local, e `MCP_SECRET_TOKEN` nas demais.
No Claude Code, `.claude/settings.json` exige aprovação do Gabriel para SQL de escrita, scripts admin, `vps_run_command` e limpeza de disco. Para diagnóstico, prefira as ferramentas de leitura.

## Antes de escrever em produção

Siga a seção "Deploy" do `CLAUDE.md`: compare o `sha256sum` dos arquivos na VPS com o `HEAD` (se
divergirem, pare e avise), aplique só o diff, faça backup, rode `node --check`, reinicie só o PM2
`server` e confirme `/health` = 200. Depois commite e dê push, senão o próximo deploy por Actions
sobrescreve o hotfix. Banco, migrações e limpeza de disco só com pedido explícito do Gabriel.

## Hotfix rápido (preferir nesta ordem)

1. **`vps_hotfix_bundle`** — N arquivos relativos + 1 confirm + restart  
2. **`vps_stage_release`** → **`vps_deploy_release`** — tarball em `.releases/`  
3. **`fitflow_run_admin_script` / `fitflow_apply_sql`** — whitelist versionada  
4. **`vps_deploy_file` / `vps_write_file`** — arquivo único  
5. **`vps_run_command`** — último recurso

Diagnóstico: `fitflow_api_status`, `vps_health`, `vps_get_logs`, SELECT tools, `vps_list_releases`.

## Configuração

- Claude Code: `.mcp.json` → `servidor/scripts/admin/mcp-bridge.js` (lê `servidor/.env` sozinho)
- Cursor: `.cursor/mcp.json` + `.cursor/scripts/mcp-fgaos-vps.sh` → `mcp-bridge.js`
- Código: `servidor/src/mcp_server.js`, `mcp_security.js`, `mcp_helpers.js`, `mcp_fitflow_tools.js`

### Env na VPS e local (`servidor/.env`)

```bash
MCP_SECRET_TOKEN="..."          # mutação (Cursor)
MCP_READONLY_TOKEN="..."        # só leitura (scripts/monitor)
MCP_ALLOWED_IPS="201.139.187.162"  # opcional; atualize se o IP mudar
MCP_RATE_LIMIT_READ=120
MCP_RATE_LIMIT_MUTATE=30
```

## Regras

1. Mutação → `confirm: true`
2. Hard-block: `rm -rf /`, `mkfs`, `shutdown`/`reboot`
3. Write sob `/root/servidor_tcp` e `/tmp`
4. Nunca commitar tokens
5. Deploy padrão continua sendo push `main` → GitHub Actions; MCP = hotfix/diagnóstico

## Troubleshooting

| Problema | Solução |
|---|---|
| 403 IP | Atualizar `MCP_ALLOWED_IPS` na VPS + restart |
| 403 tool | Token readonly tentou mutação — use `MCP_SECRET_TOKEN` |
| 429 | Esperar janela / subir limite |
| Preview | Falta `confirm: true` |
| Tools novas sumiram | Reload Window no Cursor; nova sessão no Claude Code |
