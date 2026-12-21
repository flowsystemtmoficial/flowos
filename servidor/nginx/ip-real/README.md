# IP real na porta 443 (trocar o sslh pelo Nginx stream)

**Aplicado em 21/12/2026** (backup na VPS: `/root/flowos-deploy-backups/ip-real-20261221-125537`). Antes, o `sslh` entregava tudo ao Nginx como `127.0.0.1`, então os limites de requisição e de login valiam para todos os usuários juntos.

## Antes
- Horário de pouco uso. A troca derruba as conexões abertas na 443.
- Uma sessão SSH aberta na **porta 22** e o console web da DigitalOcean à mão.

## Aplicar
Copie esta pasta para `/root/ip-real/` na VPS (os arquivos precisam ter fim de linha LF) e rode destacado:

```bash
systemd-run --unit=fgaos-ip-real --collect /bin/bash /root/ip-real/apply.sh
journalctl -u fgaos-ip-real --no-pager
```

## Conferir e confirmar (em até 10 minutos, senão desfaz sozinho)
1. `https://api.fgaos.com.br/health` responde 200.
2. `ssh -p 443 root@api.fgaos.com.br` entra.
3. `tail /var/log/nginx/access.log` mostra IPs públicos.
4. Confirmar: `systemctl stop fgaos-ip-real-rollback.timer`

Depois: `certbot renew --dry-run`.

## Desfazer na mão
```bash
bash /root/flowos-deploy-backups/ip-real-<data>/rollback.sh /root/flowos-deploy-backups/ip-real-<data>
```

## O que muda
- A jail `nginx-limit-req` do fail2ban hoje não age (só vê `127.0.0.1`). Passará a bloquear por 1 h IPs que estourarem o limite várias vezes.
- O SSH pela 443 continua aparecendo como `127.0.0.1` para o sshd, como hoje.
- `/mcp` segue vendo `127.0.0.1`, para o `MCP_ALLOWED_IPS` não passar a bloquear de repente.
