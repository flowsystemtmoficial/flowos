#!/usr/bin/env bash
set -euo pipefail
umask 077
cd /root/servidor_tcp
snapshot=${1:?Informe o snapshot restic para testar}
restore_dir=$(mktemp -d /tmp/fga-communications-restore.XXXXXX)
compose=(docker compose -f docker-compose.communications.yml)
comm_database="test_restore_communications_$$"
evolution_database="test_restore_evolution_$$"
created_databases=()
cleanup() {
  for database in "${created_databases[@]}"; do
    "${compose[@]}" exec -T communications-postgres dropdb -U fga_communications --if-exists "$database"
  done
  case "$restore_dir" in /tmp/fga-communications-restore.*) rm -r -- "$restore_dir" ;; esac
}
trap cleanup EXIT
restic restore "$snapshot" --target "$restore_dir"
comm_dump=$(find "$restore_dir" -name communications.dump -type f -print -quit)
evolution_dump=$(find "$restore_dir" -name evolution.dump -type f -print -quit)
sessions=$(find "$restore_dir" -name sessions.tar -type f -print -quit)
test -n "$comm_dump" && test -n "$evolution_dump" && test -n "$sessions"
for database in "$comm_database" "$evolution_database"; do
  "${compose[@]}" exec -T communications-postgres createdb -U fga_communications "$database"
  created_databases+=("$database")
done
"${compose[@]}" exec -T communications-postgres pg_restore -U fga_communications -d "$comm_database" --exit-on-error < "$comm_dump"
"${compose[@]}" exec -T communications-postgres pg_restore -U fga_communications -d "$evolution_database" --exit-on-error < "$evolution_dump"
"${compose[@]}" exec -T communications-postgres psql -U fga_communications -d "$comm_database" -v ON_ERROR_STOP=1 -c 'SELECT count(*) FROM comm_channels; SELECT count(*) FROM comm_messages;'
tar -tf "$sessions" >/dev/null
echo 'Restauração lógica e arquivo de sessões verificados em bancos temporários.'
