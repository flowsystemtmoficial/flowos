#!/usr/bin/env bash
# Troca o sslh pelo Nginx stream. Rodar destacado (ver README.md): parar o sslh derruba
# as conexões da porta 443, inclusive a sessão que chamou o script.
set -Eeuo pipefail

SITE=/etc/nginx/sites-enabled/fgaos-api
NGINX_CONF=/etc/nginx/nginx.conf
STREAM=/etc/nginx/stream-fgaos.conf
DIR=$(cd "$(dirname "$0")" && pwd)
BK=/root/flowos-deploy-backups/ip-real-$(date +%Y%m%d-%H%M%S)

[[ $EUID -eq 0 ]] || { echo 'Rode como root.' >&2; exit 1; }
[[ ! -e $STREAM ]] || { echo 'Já aplicado.' >&2; exit 1; }
systemctl is-active --quiet sslh || { echo 'sslh não está ativo; confira antes.' >&2; exit 1; }
grep -q 'listen 127.0.0.1:4433 ssl;' "$SITE" || { echo 'Site diferente do esperado.' >&2; exit 1; }

DEBIAN_FRONTEND=noninteractive apt-get install -y -qq libnginx-mod-stream
nginx -t

mkdir -p "$BK"
cp -p "$SITE" "$BK/fgaos-api"
cp -p "$NGINX_CONF" "$BK/nginx.conf"
cp "$DIR/rollback.sh" "$BK/rollback.sh"
echo "Backup em $BK"

# Se ninguém confirmar em 10 minutos, volta sozinho para o sslh.
systemd-run --unit=fgaos-ip-real-rollback --on-active=10min /bin/bash "$BK/rollback.sh" "$BK"

fail() {
  trap - ERR
  echo 'Falhou: desfazendo.' >&2
  systemctl stop fgaos-ip-real-rollback.timer || true
  bash "$BK/rollback.sh" "$BK"
  exit 1
}
trap fail ERR

python3 "$DIR/edit_config.py" "$SITE" "$NGINX_CONF" "$STREAM"
cp "$DIR/stream-fgaos.conf" "$STREAM"
nginx -t

systemctl disable --now sslh
systemctl reload nginx
sleep 3

# O reload não devolve erro se não conseguir abrir a porta: testar de verdade.
curl --fail --silent --show-error --max-time 10 --resolve api.fgaos.com.br:443:127.0.0.1 https://api.fgaos.com.br/health >/dev/null
banner=$(timeout 10 bash -c 'exec 3<>/dev/tcp/127.0.0.1/443; printf "SSH-2.0-check\r\n" >&3; head -c 4 <&3')
[[ $banner == SSH- ]]

trap - ERR
echo 'Aplicado. Teste de fora (HTTPS e ssh -p 443) e, se estiver tudo certo, confirme:'
echo '  systemctl stop fgaos-ip-real-rollback.timer'
