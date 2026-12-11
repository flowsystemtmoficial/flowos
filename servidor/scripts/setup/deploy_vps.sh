#!/bin/bash

# ==========================================
# Script de Deploy — FlowOS TCP Server
# v3.0 — Traccar Edition
# ==========================================

# Configurações da VPS
VPS_USER="root"
VPS_IP="167.172.136.42"
VPS_PATH="/root/servidor_tcp"
PM2_APP_NAME="server"

# Flags
FULL_SETUP=false
TRACCAR_SETUP=false
if [[ "$1" == "--full-setup" ]]; then
  FULL_SETUP=true
fi
if [[ "$1" == "--traccar-setup" ]]; then
  TRACCAR_SETUP=true
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

echo "🚀 Iniciando deploy do FlowOS para a VPS ($VPS_IP)..."

# ── Envia arquivos (rsync) ────────────────────────────────────────────────────
rsync -avz \
  --exclude 'node_modules' \
  --exclude '.env' \
  --exclude 'pnpm-lock.yaml' \
  --exclude 'traccar-data' \
  "$SCRIPT_DIR/" $VPS_USER@$VPS_IP:$VPS_PATH/

if [ $? -ne 0 ]; then
  echo "❌ Ocorreu um erro ao enviar os arquivos. Verifique sua conexão SSH."
  exit 1
fi

echo "✅ Arquivos enviados com sucesso!"

# ── Setup completo (primeira vez ou manutenção) ───────────────────────────────
if [ "$FULL_SETUP" = true ]; then
  echo ""
  echo "🔧 Modo FULL SETUP ativado — configurando VPS completa..."
  echo "   Isso inclui: Swap, PostgreSQL, PostGIS, Schemas Prisma"
  echo ""

  ssh $VPS_USER@$VPS_IP "chmod +x $VPS_PATH/scripts/setup/*.sh"

  # Fase 1: Credenciais
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo "  1/5 — Gerando credenciais..."
  ssh $VPS_USER@$VPS_IP "bash $VPS_PATH/scripts/setup/03_generate_env.sh"

  # Fase 2: Swap
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo "  2/5 — Configurando Swap..."
  ssh $VPS_USER@$VPS_IP "bash $VPS_PATH/scripts/setup/01_setup_swap.sh"

  # Fase 3: PostgreSQL + PostGIS
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo "  3/5 — Configurando PostgreSQL + PostGIS..."
  ssh $VPS_USER@$VPS_IP "source /root/.flowos_credentials && bash $VPS_PATH/scripts/setup/02_setup_postgres.sh"

  # Fase 4: Instalar deps Node.js
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo "  4/5 — Instalando dependências Node.js..."
  ssh $VPS_USER@$VPS_IP "cd $VPS_PATH && npm install --omit=dev"

  # Fase 5: Schemas Prisma
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo "  5/5 — Aplicando schemas Prisma..."
  ssh $VPS_USER@$VPS_IP "bash $VPS_PATH/scripts/setup/04_run_migrations.sh"

  echo ""
  echo "✅ Setup completo finalizado!"
fi

# ── Setup do Traccar (primeira vez ou reinstalação) ───────────────────────────
if [ "$TRACCAR_SETUP" = true ]; then
  echo ""
  echo "🐳 Modo TRACCAR SETUP ativado — instalando motor GPS..."
  echo ""

  ssh $VPS_USER@$VPS_IP "chmod +x $VPS_PATH/scripts/setup/*.sh"
  ssh -t $VPS_USER@$VPS_IP "bash $VPS_PATH/scripts/setup/05_setup_traccar.sh"

  echo ""
  echo "✅ Traccar instalado e configurado!"
  exit 0
fi

# ── Deploy normal: reinicia Node.js e recarrega Traccar ──────────────────────
echo ""
echo "🔄 Atualizando servidor..."

# Instala deps e reinicia Node.js
ssh $VPS_USER@$VPS_IP "cd $VPS_PATH && npm install --omit=dev && pm2 restart $PM2_APP_NAME 2>/dev/null || pm2 start src/server.js --name $PM2_APP_NAME"
ssh $VPS_USER@$VPS_IP "pm2 save"

# Recarrega configuração do Traccar (sem derrubar conexões TCP ativas)
echo "🔄 Recarregando configuração do Traccar..."
ssh $VPS_USER@$VPS_IP "cd $VPS_PATH && docker compose restart traccar 2>/dev/null || echo 'Traccar não rodando (execute --traccar-setup)'"

echo ""
echo "🎉 Deploy concluído com sucesso!"
echo ""
echo "   Comandos disponíveis:"
echo "   bash deploy_vps.sh                → deploy normal (reinicia Node.js + Traccar)"
echo "   bash deploy_vps.sh --traccar-setup → instala/reinstala o Traccar na VPS"
echo "   bash deploy_vps.sh --full-setup    → setup completo da VPS (primeira vez)"
echo ""
echo "   Logs na VPS:"
echo "   ssh $VPS_USER@$VPS_IP 'pm2 logs server'                   → Node.js API"
echo "   ssh $VPS_USER@$VPS_IP 'docker compose -C $VPS_PATH logs -f traccar' → Traccar"
echo "   ssh $VPS_USER@$VPS_IP 'curl -s http://localhost:4000/health | python3 -m json.tool'"
