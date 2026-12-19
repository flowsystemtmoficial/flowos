# 👤 Scripts de Administração

Scripts utilitários para tarefas administrativas pontuais. Executar localmente com `node`.

> **Requisito:** variáveis de ambiente carregadas (`.env` no diretório `servidor/`)

## Scripts

| Script | Descrição | Uso |
|---|---|---|
| `create_admin.js` | Cria um usuário admin na plataforma | `node create_admin.js` |
| `migrate_imeis_to_traccar.js` | Migra IMEIs de rastreadores para o Traccar | `node migrate_imeis_to_traccar.js` |
| `mcp-bridge.js` | Ponte HTTP para comandos MCP na VPS (deploy alternativo em redes corporativas) | `node mcp-bridge.js` |
| `grill_franchise_link.js` | Liga, lista e remove unidades de uma franqueadora do GrillFlow (Dashboard Franquia) | `node grill_franchise_link.js add <franqueadora> <unidade>...` |
| `register_telegram_tasks_webhook.js` | Registra webhook do bot Telegram → `gt_tasks` | `node register_telegram_tasks_webhook.js` |

## Sobre o `mcp-bridge.js`

Usado quando a porta 22 (SSH) está bloqueada por firewall corporativo. Expõe a API da VPS localmente para que os comandos MCP sejam roteados via HTTPS na porta 443.

### Integração com o Cursor

O projeto já inclui a configuração MCP em `.cursor/mcp.json`. O script `.cursor/scripts/mcp-fgaos-vps.sh` carrega o token de `servidor/.env` e inicia a ponte automaticamente.

**Requisitos:**
- `MCP_SECRET_TOKEN` em `servidor/.env` (mesmo valor da VPS)
- Reiniciar o Cursor após alterar a config

**Ferramentas na VPS (v4):** dual-token + IP allowlist + rate-limit + `vps_hotfix_bundle` / `vps_deploy_release` — ver `.agents/skills/fgaos-vps-mcp/SKILL.md`
