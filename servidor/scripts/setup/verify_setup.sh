#!/bin/bash
# ============================================================
# Script de Verificação Final — FlowOS VPS
# Confirma que toda a infra está operacional
# ============================================================

VPS_IP="${1:-167.172.136.42}"
VPS_USER="${2:-root}"
CONTAINER="flowos-postgres"

echo ""
echo "╔══════════════════════════════════════════════════════════╗"
echo "║   FlowOS — Verificação de Infraestrutura VPS            ║"
echo "║   VPS: ${VPS_IP}                                        ║"
echo "╚══════════════════════════════════════════════════════════╝"

run_check() {
  local LABEL="$1"
  local CMD="$2"
  local RESULT
  RESULT=$(ssh "${VPS_USER}@${VPS_IP}" "$CMD" 2>&1)
  if [ $? -eq 0 ] && [ -n "$RESULT" ]; then
    echo "  ✅ $LABEL"
    echo "     $RESULT" | head -5
  else
    echo "  ❌ $LABEL — Falhou ou retornou vazio"
    echo "     Erro: $RESULT" | head -3
  fi
  echo ""
}

echo ""
echo "═══════════════ 1. MEMÓRIA SWAP ═══════════════"
run_check "Swap ativo" "swapon --show"
run_check "Swappiness" "cat /proc/sys/vm/swappiness"
run_check "Memória geral" "free -h | grep -E 'Mem|Swap'"

echo "═══════════════ 2. DOCKER ═══════════════"
run_check "Docker instalado" "docker --version"
run_check "Container flowos-postgres rodando" \
  "docker ps --filter 'name=${CONTAINER}' --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'"

echo "═══════════════ 3. BANCOS DE DADOS ═══════════════"
run_check "4 bancos criados" \
  "docker exec ${CONTAINER} psql -U flowos_user -c '\l' 2>/dev/null | grep -E 'db_grillflow|db_barberflow|db_fitflow|db_guardian'"

echo "═══════════════ 4. POSTGIS (db_guardian) ═══════════════"
run_check "Versão do PostGIS" \
  "docker exec ${CONTAINER} psql -U flowos_user -d db_guardian -c 'SELECT PostGIS_Full_Version();' 2>/dev/null | head -4"

run_check "Extensões instaladas em db_guardian" \
  "docker exec ${CONTAINER} psql -U flowos_user -d db_guardian -c 'SELECT name, installed_version FROM pg_available_extensions WHERE installed_version IS NOT NULL ORDER BY name;' 2>/dev/null"

echo "═══════════════ 5. TABELAS GUARDIAN ═══════════════"
run_check "Tabelas criadas no db_guardian" \
  "docker exec ${CONTAINER} psql -U flowos_user -d db_guardian -c '\dt' 2>/dev/null"

echo "═══════════════ 6. SERVIDOR TCP (PM2) ═══════════════"
run_check "Status PM2" "pm2 list 2>/dev/null | grep -E 'name|server'"
run_check "Porta 5000 (TCP J16)" "ss -tlnp | grep 5000"
run_check "Porta 4000 (Proxy Clerk)" "ss -tlnp | grep 4000"

echo "═══════════════ 7. COLUNA PostGIS em gt_history ═══════════════"
run_check "Coluna location (GEOMETRY) em gt_history" \
  "docker exec ${CONTAINER} psql -U flowos_user -d db_guardian -c \"\SELECT column_name, data_type, udt_name FROM information_schema.columns WHERE table_name='gt_history' AND column_name='location';\" 2>/dev/null"

echo ""
echo "╔══════════════════════════════════════════════════════════╗"
echo "║  Verificação concluída!                                 ║"
echo "║  Para verificar em tempo real na VPS, acesse:          ║"
echo "║  ssh ${VPS_USER}@${VPS_IP}                             ║"
echo "║  docker logs ${CONTAINER} --tail 20                    ║"
echo "╚══════════════════════════════════════════════════════════╝"
