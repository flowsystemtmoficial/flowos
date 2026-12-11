---
name: a360-deploy
description: Orquestrador de deploy seguro para a VPS (via MCP fgaos-vps) e Web PWA (Vercel ou Flutter build).
---

# Skill: /a360:deploy

Use esta skill quando o usuário solicitar `/a360:deploy` após a aprovação de um Milestone ou hotfix.

## O que esta skill faz
1. **Identifica o Escopo**:
   - Se for alteração de backend (`servidor/`): utiliza o MCP `fgaos-vps` (porta HTTPS 443) com confirmação e restart do pm2.
   - Se for alteração de frontend (`frontend/`): roda o build web sem a flag obsoleta `--web-renderer` e orienta o deploy na Vercel ou VPS.
