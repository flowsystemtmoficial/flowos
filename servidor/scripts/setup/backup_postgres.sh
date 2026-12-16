#!/usr/bin/env bash
# ==========================================
# backup_postgres.sh — FlowOS
# Backup diário de TODOS os bancos dos dois containers Postgres da VPS,
# validação do arquivo, envio ao Google Drive (rclone) e retenção local.
#
# Cron (VPS):  0 3 * * * /bin/bash /root/servidor_tcp/scripts/setup/backup_postgres.sh >> /var/log/backup_postgres.log 2>&1
#
# Falha com exit != 0 se qualquer dump sair vazio/corrompido (antes o pipe
# com gzip escondia o erro e gerava arquivos de 136 bytes).
# ==========================================
set -euo pipefail
umask 077

BACKUP_DIR="${BACKUP_DIR:-/root/backups}"
RETENTION_DAYS="${RETENTION_DAYS:-14}"
REMOTE="${REMOTE:-gdrive:FlowOS_Backups}"
MIN_BYTES="${MIN_BYTES:-2048}"   # dump válido nunca é menor que isso
STAMP=$(date +%Y-%m-%d_%H-%M-%S)

# container | usuário (superuser do container)
TARGETS=(
  "flowos-postgres|flowos_user"
  "servidor_tcp-communications-postgres-1|fga_communications|postgres"   # 3º campo: banco a ignorar (vazio)
)

mkdir -p "$BACKUP_DIR"
echo "=== BACKUP POSTGRES $STAMP ==="
failed=0
files=()

for t in "${TARGETS[@]}"; do
  IFS='|' read -r container user skip <<< "$t"
  dbs=$(docker exec "$container" psql -U "$user" -d postgres -Atc \
        "select datname from pg_database where not datistemplate and datallowconn and datname <> '${skip:-__none__}'" || true)
  if [ -z "$dbs" ]; then
    echo "ERRO: não consegui listar bancos de $container" >&2; failed=1; continue
  fi
  for db in $dbs; do
    out="$BACKUP_DIR/${container}__${db}__${STAMP}.dump"
    echo "-> $container/$db"
    # -Fc: formato custom (já comprimido), restaurável com pg_restore
    if ! docker exec "$container" pg_dump -U "$user" -d "$db" -Fc > "$out.tmp"; then
      echo "ERRO: pg_dump falhou em $container/$db" >&2; rm -f "$out.tmp"; failed=1; continue
    fi
    size=$(stat -c %s "$out.tmp")
    if [ "$size" -lt "$MIN_BYTES" ] || ! docker exec -i "$container" pg_restore -l < "$out.tmp" >/dev/null 2>&1; then
      echo "ERRO: dump inválido/vazio em $container/$db ($size bytes)" >&2; rm -f "$out.tmp"; failed=1; continue
    fi
    mv "$out.tmp" "$out"
    echo "   ok: $(basename "$out") ($size bytes)"
    files+=("$out")
  done
done

# Envio off-site (só se houver arquivos novos)
if [ "${#files[@]}" -gt 0 ]; then
  if rclone copy "$BACKUP_DIR" "$REMOTE" --include "*__${STAMP}.dump" --max-age 1d; then
    echo "Enviado ao $REMOTE"
  else
    echo "ERRO: falha no upload para $REMOTE" >&2; failed=1
  fi
fi

# Retenção local (inclui limpar os .gz vazios legados)
find "$BACKUP_DIR" -type f \( -name '*.dump' -o -name 'backup_db_guardian_*.sql.gz' \) -mtime +"$RETENTION_DAYS" -delete

if [ "$failed" -ne 0 ]; then
  echo "=== BACKUP COM FALHAS ===" >&2; exit 1
fi
echo "=== BACKUP OK (${#files[@]} bancos) ==="
