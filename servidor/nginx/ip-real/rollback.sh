#!/usr/bin/env bash
# Volta para o sslh. Uso: rollback.sh <pasta-do-backup>
set -uo pipefail
BK=${1:?Informe a pasta do backup (/root/flowos-deploy-backups/ip-real-...)}
[[ -f $BK/fgaos-api && -f $BK/nginx.conf ]] || { echo "Backup incompleto em $BK" >&2; exit 1; }

cp -p "$BK/fgaos-api" /etc/nginx/sites-enabled/fgaos-api
cp -p "$BK/nginx.conf" /etc/nginx/nginx.conf
rm -f /etc/nginx/stream-fgaos.conf
nginx -t && systemctl reload nginx

systemctl enable sslh
for _ in 1 2 3 4 5; do
  sleep 2
  systemctl restart sslh
  sleep 1
  if ss -tlnp | grep -E ':443 ' | grep -q sslh; then
    echo 'sslh de volta na porta 443.'
    exit 0
  fi
done
echo 'ATENÇÃO: sslh não voltou. Use o SSH na porta 22 ou o console da DigitalOcean.' >&2
exit 1
