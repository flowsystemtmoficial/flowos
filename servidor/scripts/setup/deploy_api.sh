#!/usr/bin/env bash
# Run by GitHub Actions only; never restarts infrastructure or applies migrations.
set -Eeuo pipefail
cd /root/servidor_tcp
: "${FLOWOS_BACKUP:?Missing pre-deployment snapshot}"
: "${FLOWOS_RELEASE:?Missing staged release}"
[[ "$FLOWOS_BACKUP" == /root/flowos-deploy-backups/* && -d "$FLOWOS_BACKUP/src" ]] || exit 1
[[ "$FLOWOS_RELEASE" == /root/flowos-deploy-incoming/* && -d "$FLOWOS_RELEASE/src" ]] || exit 1

healthcheck() {
  local port
  port=$(node --input-type=module -e "import 'dotenv/config'; const p=Number(process.env.HTTP_PORT || 4000); if(!Number.isInteger(p)||p<1||p>65535) process.exit(1); console.log(p)")
  curl --fail --silent --show-error --max-time 10 --retry 8 --retry-delay 3 --retry-connrefused --retry-all-errors "http://127.0.0.1:${port}/health" >/dev/null
}

restart_api() {
  if pm2 describe server >/dev/null 2>&1; then
    pm2 restart server --update-env
  else
    pm2 start src/server.js --name server
  fi
}

restart_running_workers() {
  local worker
  for worker in infrastructure-data-worker communications-worker; do
    if pm2 describe "$worker" >/dev/null 2>&1; then
      pm2 restart "$worker" --update-env
    fi
  done
}

rollback() {
  trap - ERR
  echo 'Deployment failed. Restoring the previous API source and locked dependencies.' >&2
  # --delete is restricted to the application source, never uploads/databases/.env.
  rsync -a --delete "$FLOWOS_BACKUP/src/" /root/servidor_tcp/src/
  cp "$FLOWOS_BACKUP/package.json" "$FLOWOS_BACKUP/package-lock.json" /root/servidor_tcp/
  if npm ci --omit=dev && restart_api && healthcheck && restart_running_workers; then
    pm2 save
    echo 'Previous API restored. Database and persistent files were not changed.' >&2
  else
    echo 'ROLLBACK FAILED: inspect the server before attempting another deployment.' >&2
  fi
  exit 1
}
trap rollback ERR

rsync -a --delete "$FLOWOS_RELEASE/src/" /root/servidor_tcp/src/
rsync -a --exclude 'src/' --exclude '.env*' --exclude 'node_modules' \
  --exclude 'public/uploads/' --exclude 'public/downloads/' --exclude 'traccar-data/' \
  "$FLOWOS_RELEASE/" /root/servidor_tcp/
npm ci --omit=dev
mkdir -p public/downloads/{apks,android,windows,icons}
restart_api
healthcheck
restart_running_workers
pm2 save
echo 'API deployed and healthy.'
