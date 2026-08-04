#!/bin/bash

# ==========================================
# Script de Deploy — FlowOS TCP Server
# v2.0 — PostgreSQL Edition
# ==========================================

# Configurações da VPS
VPS_USER="root"
VPS_IP="167.172.136.42"
VPS_PATH="/root/servidor_tcp"
PM2_APP_NAME="server"

# Flags
FULL_SETUP=false
if [[ "$1" == "--full-setup" ]]; then
  FULL_SETUP=true
fi

echo "🚀 Iniciando deploy do Servidor TCP para a VPS ($VPS_IP)..."

# ── Envia arquivos (rsync) ────────────────────────────────────────────────────
rsync -avz \
  --exclude 'node_modules' \
  --exclude '.env' \
  --exclude 'pnpm-lock.yaml' \
  /home/dass/Desktop/flowOS/servidor/ $VPS_USER@$VPS_IP:$VPS_PATH/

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

  ssh $VPS_USER@$VPS_IP "chmod +x $VPS_PATH/scripts/*.sh"

  # Fase 1: Credenciais (gera senha + DATABASE_URLs completas)
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo "  1/5 — Gerando credenciais..."
  ssh $VPS_USER@$VPS_IP "bash $VPS_PATH/scripts/03_generate_env.sh"

  # Fase 2: Swap
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo "  2/5 — Configurando Swap..."
  ssh $VPS_USER@$VPS_IP "bash $VPS_PATH/scripts/01_setup_swap.sh"

  # Fase 3: PostgreSQL + PostGIS + 4 bancos
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo "  3/5 — Configurando PostgreSQL + PostGIS..."
  ssh $VPS_USER@$VPS_IP "source /root/.flowos_credentials && bash $VPS_PATH/scripts/02_setup_postgres.sh"

  # Fase 4: Instalar deps Node.js
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo "  4/5 — Instalando dependências Node.js..."
  ssh $VPS_USER@$VPS_IP "cd $VPS_PATH && npm install --omit=dev"

  # Fase 5: Schemas Prisma + PostGIS column (usa script dedicado)
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo "  5/5 — Aplicando schemas Prisma..."
  ssh $VPS_USER@$VPS_IP "bash $VPS_PATH/scripts/04_run_migrations.sh"

  echo ""
  echo "✅ Setup completo finalizado!"
fi

# ── Reinicia o servidor TCP no PM2 ────────────────────────────────────────────
echo "🔄 Reiniciando o servidor TCP no PM2..."
ssh $VPS_USER@$VPS_IP "cd $VPS_PATH && npm install --omit=dev && pm2 restart $PM2_APP_NAME 2>/dev/null || pm2 start src/server.js --name $PM2_APP_NAME"
ssh $VPS_USER@$VPS_IP "pm2 save"

echo ""
echo "🎉 Deploy concluído com sucesso!"
echo "   Para setup completo (primeira vez): bash deploy_vps.sh --full-setup"
echo "   Health check: ssh $VPS_USER@$VPS_IP 'curl -s http://localhost:$HTTP_PORT/health'"
