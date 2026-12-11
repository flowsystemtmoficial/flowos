#!/usr/bin/env bash
set -euo pipefail
umask 077
cd /root/servidor_tcp
: "${RESTIC_REPOSITORY:?Configure um destino externo para o backup}"
: "${RESTIC_PASSWORD:?Configure a senha do backup}"
case "$RESTIC_REPOSITORY" in
  s3:*|sftp:*|b2:*|azure:*|gs:*|rest:*) ;;
  *) echo 'O backup exige repositório fora da VPS.' >&2; exit 1 ;;
esac
compose=(docker compose -f docker-compose.communications.yml)
backup_dir=$(mktemp -d /tmp/fga-communications-backup.XXXXXX)
cleanup() {
  "${compose[@]}" start evolution >/dev/null
  pm2 restart communications-worker >/dev/null
  rm -f -- "$backup_dir/communications.dump" "$backup_dir/evolution.dump" "$backup_dir/sessions.tar"
  rmdir -- "$backup_dir"
}
trap cleanup EXIT
pm2 stop communications-worker >/dev/null
"${compose[@]}" stop evolution >/dev/null
"${compose[@]}" exec -T communications-postgres pg_dump -U fga_communications -d db_communications -Fc > "$backup_dir/communications.dump"
"${compose[@]}" exec -T communications-postgres pg_dump -U fga_communications -d evolution -Fc > "$backup_dir/evolution.dump"
"${compose[@]}" run --rm --no-deps --entrypoint tar evolution -C /evolution/instances -cf - . > "$backup_dir/sessions.tar"
"${compose[@]}" start evolution >/dev/null
pm2 restart communications-worker >/dev/null
restic snapshots >/dev/null
restic backup "$backup_dir" --tag fga-communications
restic forget --tag fga-communications --keep-daily 7 --keep-weekly 4 --keep-monthly 3 --prune
restic check
