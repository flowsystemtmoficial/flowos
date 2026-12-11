---
name: a360-retomar
description: Recupera o contexto da última sessão lendo docs/HANDOFF.md e continua o trabalho imediatamente.
---

# Skill: /a360:retomar

Use esta skill quando o usuário iniciar uma nova conversa e disser `/a360:retomar` ou perguntar "onde paramos?".

## O que esta skill faz
1. Lê `docs/HANDOFF.md`.
2. Lê o status dos slots via `node scripts/ai-team/cli.js status <M>`.
3. Informa o fundador e sugere o próximo comando de ação.
