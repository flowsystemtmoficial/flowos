#!/bin/bash
# ============================================================
# MASTER SETUP — FlowOS VPS
# Orquestra toda a configuração via SSH na ordem correta
# 
# Uso: bash 00_master_setup.sh
#      bash 00_master_setup.sh [VPS_IP] [VPS_USER]
# ============================================================

VPS_IP="${1:-167.172.136.42}"
VPS_USER="${2:-root}"
VPS_PATH="/root/servidor_tcp"
LOCAL_SERVIDOR="/home/dass/Desktop/flowOS/servidor"

echo ""
echo "╔══════════════════════════════════════════════════════════════╗"
echo "║   FlowOS — Master Setup VPS                                 ║"
echo "║   Destino: ${VPS_USER}@${VPS_IP}:${VPS_PATH}               ║"
echo "╚══════════════════════════════════════════════════════════════╝"

# Função helper para executar remote
remote() {
  ssh "${VPS_USER}@${VPS_IP}" "$@"
}

# Verifica conectividade SSH
echo "🔌 Testando conexão SSH..."
if ! ssh -o ConnectTimeout=10 "${VPS_USER}@${VPS_IP}" "echo 'SSH OK'" &>/dev/null; then
  echo "❌ Falha na conexão SSH com ${VPS_IP}"
  exit 1
fi
echo "✅ Conexão SSH estabelecida"

# ── FASE 0: Enviar scripts para a VPS ────────────────────────────────────────
echo ""
echo "📤 Enviando scripts para a VPS..."
rsync -avz --mkpath \
  "${LOCAL_SERVIDOR}/scripts/" \
  "${VPS_USER}@${VPS_IP}:${VPS_PATH}/scripts/"

rsync -avz --mkpath \
  "${LOCAL_SERVIDOR}/prisma/" \
  "${VPS_USER}@${VPS_IP}:${VPS_PATH}/prisma/"

# Envia o server.js refatorado
rsync -avz \
  --exclude 'node_modules' \
  --exclude '.env' \
  "${LOCAL_SERVIDOR}/src/" \
  "${VPS_USER}@${VPS_IP}:${VPS_PATH}/src/"

# Torna scripts executáveis
remote "chmod +x ${VPS_PATH}/scripts/*.sh"
echo "✅ Scripts enviados e permissões configuradas"

# ── FASE 1: Gerar credenciais (ANTES do postgres) ─────────────────────────────
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  FASE 1: Gerando credenciais seguras..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
remote "bash ${VPS_PATH}/scripts/03_generate_env.sh"

# ── FASE 2: Swap de memória ───────────────────────────────────────────────────
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  FASE 2: Configurando Swap..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
remote "bash ${VPS_PATH}/scripts/01_setup_swap.sh"

# ── FASE 3: PostgreSQL + PostGIS ──────────────────────────────────────────────
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  FASE 3: Configurando PostgreSQL + PostGIS..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
remote "source /root/.flowos_credentials && bash ${VPS_PATH}/scripts/02_setup_postgres.sh"

# ── FASE 4: Instalar dependências Node.js ─────────────────────────────────────
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  FASE 4: Instalando dependências Node.js..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
remote "cd ${VPS_PATH} && npm install --omit=dev"

# ── FASE 5: Rodar migrações Prisma ───────────────────────────────────────────
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  FASE 5: Rodando migrações Prisma..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

remote "source /root/.flowos_credentials && cd ${VPS_PATH}/prisma && npm install && \
  DATABASE_URL=\"postgresql://\${FLOWOS_DB_USER}:\${FLOWOS_DB_PASSWORD}@localhost:5432/db_guardian?schema=public\" \
  npx prisma migrate deploy --schema=./guardian/schema.prisma 2>&1 || echo 'Usando db push para primeira vez...' && \
  DATABASE_URL=\"postgresql://\${FLOWOS_DB_USER}:\${FLOWOS_DB_PASSWORD}@localhost:5432/db_guardian?schema=public\" \
  npx prisma db push --schema=./guardian/schema.prisma --accept-data-loss"

remote "source /root/.flowos_credentials && cd ${VPS_PATH}/prisma && \
  DATABASE_URL=\"postgresql://\${FLOWOS_DB_USER}:\${FLOWOS_DB_PASSWORD}@localhost:5432/db_grillflow?schema=public\" \
  npx prisma db push --schema=./grillflow/schema.prisma --accept-data-loss"

remote "source /root/.flowos_credentials && cd ${VPS_PATH}/prisma && \
  DATABASE_URL=\"postgresql://\${FLOWOS_DB_USER}:\${FLOWOS_DB_PASSWORD}@localhost:5432/db_barberflow?schema=public\" \
  npx prisma db push --schema=./barberflow/schema.prisma --accept-data-loss"

remote "source /root/.flowos_credentials && cd ${VPS_PATH}/prisma && \
  DATABASE_URL=\"postgresql://\${FLOWOS_DB_USER}:\${FLOWOS_DB_PASSWORD}@localhost:5432/db_fitflow?schema=public\" \
  npx prisma db push --schema=./fitflow/schema.prisma --accept-data-loss"

echo "✅ Migrações concluídas"

# ── FASE 6: Reiniciar servidor TCP no PM2 ────────────────────────────────────
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  FASE 6: Reiniciando servidor TCP no PM2..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
remote "cd ${VPS_PATH} && pm2 restart server 2>/dev/null || pm2 start src/server.js --name server"
remote "pm2 save"
remote "pm2 list"

# ── FASE 7: Verificação final ─────────────────────────────────────────────────
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  FASE 7: Verificação final..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
bash "$(dirname "$0")/verify_setup.sh" "$VPS_IP" "$VPS_USER"

echo ""
echo "╔══════════════════════════════════════════════════════════════╗"
echo "║   🎉 SETUP COMPLETO! FlowOS VPS está pronto.               ║"
echo "║                                                             ║"
echo "║   Próximos passos:                                         ║"
echo "║   1. Copie as DATABASE_URL para os apps Flutter/Next.js   ║"
echo "║   2. Configure as conexões nos apps mobile                 ║"
echo "║   3. Desative o Convex gradualmente (após validação)       ║"
echo "╚══════════════════════════════════════════════════════════════╝"
