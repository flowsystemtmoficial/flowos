#!/usr/bin/env bash
# ==========================================
# backup_postgres.sh — FlowOS
# Backup diário da VPS:
#   - dump de TODOS os bancos dos dois containers Postgres (validado);
#   - tar dos volumes evolution-sessions e traccar-data (H2);
#   - tar das configs (.env, traccar.xml, Nginx, Let's Encrypt);
#   - cópia de public/uploads.
# Tudo sai da VPS somente por um remoto "rclone crypt". Sem ele, nada é enviado
# e o script falha e avisa. Configuração e restauração: ver README.md desta pasta.
#
# Cron (VPS):  0 3 * * * /bin/bash /root/servidor_tcp/scripts/setup/backup_postgres.sh >> /var/log/backup_postgres.log 2>&1
# Testar aviso: bash backup_postgres.sh --testar-aviso
#
# Falha com exit != 0 se qualquer etapa falhar; as demais continuam rodando.
# ==========================================
set -euo pipefail
umask 077

APP_DIR="${APP_DIR:-/root/servidor_tcp}"
BACKUP_DIR="${BACKUP_DIR:-/root/backups}"
RETENTION_DAYS="${RETENTION_DAYS:-14}"              # dumps locais
ARCHIVE_RETENTION_DAYS="${ARCHIVE_RETENTION_DAYS:-3}"   # tars locais (são maiores)
CRYPT_REMOTE="${CRYPT_REMOTE:-flowos-crypt}"        # nome do remoto rclone crypt, sem ":"
MIN_BYTES="${MIN_BYTES:-2048}"   # dump válido nunca é menor que isso
ETC_DIR="${ETC_DIR:-/etc}"
TRACCAR_CONTAINER="${TRACCAR_CONTAINER:-traccar}"
TRACCAR_VOLUME="${TRACCAR_VOLUME:-servidor_tcp_traccar-data}"
EVOLUTION_VOLUME="${EVOLUTION_VOLUME:-servidor_tcp_evolution-sessions}"
TRACCAR_TAR_TIMEOUT="${TRACCAR_TAR_TIMEOUT:-60}"    # teto do tar com o Traccar parado
STAMP=$(date +%Y-%m-%d_%H-%M-%S)

# container | usuário (superuser do container)
TARGETS=(
  "flowos-postgres|flowos_user"
  "servidor_tcp-communications-postgres-1|fga_communications|postgres"   # 3º campo: banco a ignorar (vazio)
)

errors=()
files=()
traccar_stopped=0

fail() { echo "ERRO: $*" >&2; errors+=("$*"); }

# Lê uma chave do .env sem executar o arquivo.
env_get() {
  local v
  v=$(sed -n "s/^[[:space:]]*$1=//p" "$APP_DIR/.env" 2>/dev/null | tail -n 1 | tr -d '\r') || v=""
  v="${v%\"}"; v="${v#\"}"; v="${v%\'}"; v="${v#\'}"
  printf '%s' "$v"
}

# Aviso por Telegram (bot do .env); se não der, por e-mail (Resend).
# Os tokens vão pelo stdin do curl (-K -) para não aparecerem no `ps`.
notify() {
  local msg="$1" token chat key to from json
  token=$(env_get TELEGRAM_BOT_TOKEN)
  chat="${BACKUP_TELEGRAM_CHAT_ID:-$(env_get BACKUP_TELEGRAM_CHAT_ID)}"
  if [ -z "$chat" ]; then
    chat=$(env_get TELEGRAM_ALLOWED_CHAT_IDS); chat="${chat%%,*}"
  fi
  chat="${chat//[[:space:]]/}"
  if [ -n "$token" ] && [ -n "$chat" ]; then
    if printf 'url = "https://api.telegram.org/bot%s/sendMessage"\n' "$token" |
       curl -fsS -m 20 -K - --data-urlencode "chat_id=$chat" --data-urlencode "text=$msg" >/dev/null; then
      return 0
    fi
    echo "AVISO: falha ao avisar pelo Telegram" >&2
  fi

  key=$(env_get RESEND_API_KEY)
  to="${BACKUP_ALERT_EMAIL:-$(env_get BACKUP_ALERT_EMAIL)}"
  from=$(env_get RESEND_FROM_EMAIL); from="${from:-onboarding@resend.dev}"
  if [ -n "$key" ] && [ -n "$to" ]; then
    json="${msg//\\/\\\\}"; json="${json//\"/\\\"}"; json="${json//$'\n'/\\n}"
    from="${from//\\/\\\\}"; from="${from//\"/\\\"}"
    if printf 'header = "Authorization: Bearer %s"\n' "$key" |
       curl -fsS -m 20 -K - -H 'Content-Type: application/json' \
         -d "{\"from\":\"$from\",\"to\":[\"$to\"],\"subject\":\"FlowOS: aviso de backup\",\"text\":\"$json\"}" \
         https://api.resend.com/emails >/dev/null; then
      return 0
    fi
    echo "AVISO: falha ao avisar por e-mail" >&2
  fi
  echo "AVISO: nenhum canal de aviso funcionou (ver README.md)" >&2
  return 1
}

start_traccar() {
  [ "$traccar_stopped" -eq 1 ] || return 0
  local try
  for try in 1 2 3; do
    if docker start "$TRACCAR_CONTAINER" >/dev/null &&
       [ "$(docker inspect -f '{{.State.Running}}' "$TRACCAR_CONTAINER")" = "true" ]; then
      traccar_stopped=0
      echo "Traccar religado"
      return 0
    fi
    sleep 5
  done
  fail "TRACCAR PARADO: não consegui religar o container $TRACCAR_CONTAINER (rode: docker start $TRACCAR_CONTAINER)"
  return 1
}

# Roda sempre na saída (inclusive erro inesperado, Ctrl+C e TERM).
on_exit() {
  local rc=$?
  set +e
  trap - EXIT
  trap '' INT TERM HUP
  start_traccar
  rm -f "$BACKUP_DIR"/*"__${STAMP}."*.tmp
  if [ "$rc" -ne 0 ] && [ "${#errors[@]}" -eq 0 ]; then
    errors+=("o script abortou com código $rc")
  fi
  if [ "${#errors[@]}" -gt 0 ]; then
    echo "=== BACKUP COM FALHAS ===" >&2
    notify "$(printf 'BACKUP FlowOS FALHOU em %s (%s)\n' "$(hostname)" "$STAMP"; printf -- '- %s\n' "${errors[@]}"; printf 'Log: /var/log/backup_postgres.log')"
    exit 1
  fi
  echo "=== BACKUP OK (${#files[@]} arquivos) ==="
  exit 0
}

if [ "${1:-}" = "--testar-aviso" ]; then
  notify "Teste de aviso do backup FlowOS em $(hostname)"
  exit $?
fi

mkdir -p "$BACKUP_DIR"

# Impede duas execuções ao mesmo tempo (uma religaria o Traccar no meio do tar da outra).
exec 9>"$BACKUP_DIR/.backup.lock"
if ! flock -n 9; then
  echo "ERRO: já existe um backup em execução" >&2
  notify "BACKUP FlowOS não rodou em $(hostname): outra execução ainda está em andamento." || true
  exit 1
fi

trap on_exit EXIT
trap 'exit 130' INT TERM HUP

echo "=== BACKUP FLOWOS $STAMP ==="

# ---------- 1. Postgres ----------
for t in "${TARGETS[@]}"; do
  IFS='|' read -r container user skip <<< "$t"
  dbs=$(docker exec "$container" psql -U "$user" -d postgres -Atc \
        "select datname from pg_database where not datistemplate and datallowconn and datname <> '${skip:-__none__}'" || true)
  if [ -z "$dbs" ]; then
    fail "não consegui listar bancos de $container"; continue
  fi
  for db in $dbs; do
    out="$BACKUP_DIR/${container}__${db}__${STAMP}.dump"
    echo "-> $container/$db"
    # -Fc: formato custom (já comprimido), restaurável com pg_restore
    if ! docker exec "$container" pg_dump -U "$user" -d "$db" -Fc > "$out.tmp"; then
      fail "pg_dump falhou em $container/$db"; rm -f "$out.tmp"; continue
    fi
    size=$(stat -c %s "$out.tmp")
    if [ "$size" -lt "$MIN_BYTES" ] || ! docker exec -i "$container" pg_restore -l < "$out.tmp" >/dev/null 2>&1; then
      fail "dump inválido/vazio em $container/$db ($size bytes)"; rm -f "$out.tmp"; continue
    fi
    mv "$out.tmp" "$out"
    echo "   ok: $(basename "$out") ($size bytes)"
    files+=("$out")
  done
done

# ---------- 2. Volumes Docker ----------
volume_path() { docker volume inspect -f '{{.Mountpoint}}' "$1"; }

# Evolution continua ligado: tar sai com 1 se um arquivo de sessão mudar durante a leitura.
echo "-> volume $EVOLUTION_VOLUME"
out="$BACKUP_DIR/volume__evolution-sessions__${STAMP}.tar.gz"
if mp=$(volume_path "$EVOLUTION_VOLUME") && [ -d "$mp" ]; then
  rc=0; tar -czf "$out.tmp" -C "$mp" . || rc=$?
  if [ "$rc" -le 1 ] && gzip -t "$out.tmp"; then
    mv "$out.tmp" "$out"; files+=("$out")
    [ "$rc" -eq 0 ] || echo "   AVISO: arquivos mudaram durante a leitura"
  else
    fail "tar do volume $EVOLUTION_VOLUME falhou (código $rc)"; rm -f "$out.tmp"
  fi
else
  fail "volume $EVOLUTION_VOLUME não encontrado"
fi

# H2 só é copiado com o Traccar parado. Comprime depois de religar, para parar o mínimo.
echo "-> volume $TRACCAR_VOLUME"
out="$BACKUP_DIR/volume__traccar-data__${STAMP}.tar"
if mp=$(volume_path "$TRACCAR_VOLUME") && [ -d "$mp" ] &&
   running=$(docker inspect -f '{{.State.Running}}' "$TRACCAR_CONTAINER"); then
  stopped_ok=1
  if [ "$running" = "true" ]; then
    traccar_stopped=1   # marca antes do stop: o trap religa mesmo se ele falhar no meio
    docker stop -t 30 "$TRACCAR_CONTAINER" >/dev/null || stopped_ok=0
  fi
  if [ "$stopped_ok" -eq 1 ]; then
    rc=0; timeout "$TRACCAR_TAR_TIMEOUT" tar -cf "$out.tmp" -C "$mp" . || rc=$?
    start_traccar || true
    if [ "$rc" -eq 0 ] && gzip "$out.tmp" && mv "$out.tmp.gz" "$out.gz"; then
      files+=("$out.gz")
    else
      fail "tar do volume $TRACCAR_VOLUME falhou (código $rc; 124 = passou de ${TRACCAR_TAR_TIMEOUT}s)"
      rm -f "$out.tmp" "$out.tmp.gz"
    fi
  else
    start_traccar || true
    fail "não consegui parar o container $TRACCAR_CONTAINER; H2 não copiado"
  fi
else
  fail "volume $TRACCAR_VOLUME ou container $TRACCAR_CONTAINER não encontrado"
fi

# ---------- 3. Configs ----------
echo "-> configs"
out="$BACKUP_DIR/config__${STAMP}.tar.gz"
paths=()
for p in "$APP_DIR/.env" "$APP_DIR/traccar/traccar.xml" "$ETC_DIR/nginx" "$ETC_DIR/letsencrypt"; do
  if [ -e "$p" ]; then paths+=("${p#/}"); else fail "config ausente: $p"; fi
done
if [ "${#paths[@]}" -gt 0 ]; then
  if tar -czf "$out.tmp" -C / "${paths[@]}"; then
    mv "$out.tmp" "$out"; files+=("$out")
  else
    fail "tar das configs falhou"; rm -f "$out.tmp"
  fi
fi

# ---------- 4. Envio off-site, somente criptografado ----------
if [ "$(rclone config show "$CRYPT_REMOTE" 2>/dev/null | sed -n 's/^type *= *//p' | tr -d '\r')" != "crypt" ]; then
  fail "remoto rclone crypt '$CRYPT_REMOTE' não configurado: NADA foi enviado para fora da VPS"
else
  if [ "${#files[@]}" -gt 0 ]; then
    if rclone copy "$BACKUP_DIR" "$CRYPT_REMOTE:arquivos" --max-depth 1 --include "*__${STAMP}.*"; then
      echo "Enviado a $CRYPT_REMOTE:arquivos"
    else
      fail "falha no upload para $CRYPT_REMOTE:arquivos"
    fi
  fi
  # copy, nunca sync: arquivo apagado na VPS continua no backup.
  if [ ! -d "$APP_DIR/public/uploads" ]; then
    fail "pasta de uploads ausente: $APP_DIR/public/uploads"
  elif rclone copy "$APP_DIR/public/uploads" "$CRYPT_REMOTE:uploads"; then
    echo "Uploads copiados para $CRYPT_REMOTE:uploads"
  else
    fail "falha ao copiar uploads para $CRYPT_REMOTE:uploads"
  fi
fi

# ---------- 5. Retenção local (inclui limpar os .gz vazios legados) ----------
find "$BACKUP_DIR" -maxdepth 1 -type f \( -name '*.dump' -o -name 'backup_db_guardian_*.sql.gz' \) -mtime +"$RETENTION_DAYS" -delete ||
  fail "falha na retenção dos dumps"
find "$BACKUP_DIR" -maxdepth 1 -type f \( -name 'volume__*.tar.gz' -o -name 'config__*.tar.gz' \) -mtime +"$ARCHIVE_RETENTION_DAYS" -delete ||
  fail "falha na retenção dos tars"
