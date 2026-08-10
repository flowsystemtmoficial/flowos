#!/bin/bash
# ============================================================
# ETAPA 5: Instalação do Traccar via Docker
# FlowOS VPS Setup — SentinelaGPS
#
# O que este script faz:
#   1. Instala Docker + Docker Compose Plugin (se não instalado)
#   2. Para o servidor TCP legado (server.js no PM2)
#   3. Sobe o Traccar via docker compose
#   4. Reinicia o Node.js API (server.js v3.0 — sem TCP)
#   5. Migra os IMEIs existentes do banco para o Traccar
#   6. Verifica que tudo está funcionando
#
# Uso (na VPS):
#   bash /root/servidor_tcp/scripts/05_setup_traccar.sh
#
# Uso remoto (do seu computador):
#   ssh root@167.172.136.42 "bash /root/servidor_tcp/scripts/05_setup_traccar.sh"
# ============================================================
set -e

VPS_PATH="/root/servidor_tcp"
PM2_APP_NAME="server"
HTTP_PORT="${HTTP_PORT:-4000}"

# Cores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

echo ""
echo "╔══════════════════════════════════════════════════════════╗"
echo "║   FlowOS — Instalação do Traccar (Motor GPS)            ║"
echo "║   SentinelaGPS v3.0                                     ║"
echo "╚══════════════════════════════════════════════════════════╝"
echo ""

# ── FASE 1: Instalar Docker ──────────────────────────────────────────────────
echo -e "${CYAN}━━━ FASE 1: Verificando Docker ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

if ! command -v docker &>/dev/null; then
  echo -e "${YELLOW}⚙️  Docker não encontrado. Instalando...${NC}"
  
  # Instala dependências
  apt-get update -qq
  apt-get install -y -qq ca-certificates curl gnupg lsb-release

  # Adiciona repositório oficial do Docker
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/debian/gpg | \
    gpg --dearmor -o /etc/apt/keyrings/docker.gpg
  chmod a+r /etc/apt/keyrings/docker.gpg

  echo \
    "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
    https://download.docker.com/linux/debian \
    $(lsb_release -cs) stable" | \
    tee /etc/apt/sources.list.d/docker.list > /dev/null

  apt-get update -qq
  apt-get install -y -qq docker-ce docker-ce-cli containerd.io docker-compose-plugin

  # Habilita e inicia o Docker
  systemctl enable docker --quiet
  systemctl start docker

  echo -e "${GREEN}✅ Docker instalado com sucesso!${NC}"
else
  echo -e "${GREEN}✅ Docker já instalado: $(docker --version)${NC}"
fi

# Verifica Docker Compose Plugin
if ! docker compose version &>/dev/null; then
  echo -e "${YELLOW}⚙️  Instalando Docker Compose Plugin...${NC}"
  apt-get install -y -qq docker-compose-plugin
fi
echo -e "${GREEN}✅ Docker Compose: $(docker compose version --short)${NC}"

# ── FASE 2: Parar o servidor TCP legado ──────────────────────────────────────
echo ""
echo -e "${CYAN}━━━ FASE 2: Parando servidor TCP legado (PM2) ━━━━━━━━━━━━━━━━━${NC}"

# Para o PM2 temporariamente (a porta 5000 precisa estar livre para o Traccar)
if pm2 list | grep -q "$PM2_APP_NAME"; then
  pm2 stop "$PM2_APP_NAME" 2>/dev/null || true
  echo -e "${YELLOW}⚠️  PM2 '$PM2_APP_NAME' parado temporariamente (porta 5000 liberada para o Traccar)${NC}"
else
  echo -e "${YELLOW}ℹ️  Nenhuma instância PM2 '$PM2_APP_NAME' ativa${NC}"
fi

# Garante que a porta 5000 está livre
sleep 2
if lsof -i :5000 -t &>/dev/null; then
  echo -e "${YELLOW}⚠️  Processo ainda usando porta 5000. Matando...${NC}"
  lsof -i :5000 -t | xargs kill -9 2>/dev/null || true
  sleep 2
fi
echo -e "${GREEN}✅ Porta 5000 liberada${NC}"

# ── FASE 3: Configurar variáveis Traccar no .env ──────────────────────────────
echo ""
echo -e "${CYAN}━━━ FASE 3: Configurando variáveis do Traccar ━━━━━━━━━━━━━━━━━${NC}"

ENV_FILE="$VPS_PATH/.env"
if [ -f "$ENV_FILE" ]; then
  # Adiciona variáveis do Traccar se não existirem
  if ! grep -q "TRACCAR_API_URL" "$ENV_FILE"; then
    cat >> "$ENV_FILE" << 'ENVBLOCK'

# ── Traccar (Motor de Captura GPS) ────────────────────────────
TRACCAR_API_URL=http://localhost:8082
TRACCAR_ADMIN_USER=admin
TRACCAR_ADMIN_PASS=admin
ENVBLOCK
    echo -e "${GREEN}✅ Variáveis Traccar adicionadas ao .env${NC}"
  else
    echo -e "${GREEN}✅ Variáveis Traccar já existem no .env${NC}"
  fi
else
  echo -e "${RED}❌ Arquivo .env não encontrado em $ENV_FILE${NC}"
  echo "   Execute primeiro: bash $VPS_PATH/scripts/03_generate_env.sh"
  exit 1
fi

# ── FASE 4: Subir o Traccar via Docker Compose ────────────────────────────────
echo ""
echo -e "${CYAN}━━━ FASE 4: Subindo Traccar via Docker Compose ━━━━━━━━━━━━━━━━${NC}"

cd "$VPS_PATH"

# Pull da imagem mais recente
echo "📥 Baixando imagem do Traccar..."
docker compose pull traccar

# Sobe o container em background
echo "🚀 Subindo Traccar..."
docker compose up -d traccar

# Aguarda o Traccar inicializar (leva ~30-60s na primeira vez — JVM)
echo -e "${YELLOW}⏳ Aguardando Traccar inicializar (pode levar até 60s na primeira vez)...${NC}"
TIMEOUT=90
ELAPSED=0
until curl -s -f "http://localhost:8082/api/server" > /dev/null 2>&1; do
  sleep 5
  ELAPSED=$((ELAPSED + 5))
  echo "   ... aguardando ($ELAPSED/${TIMEOUT}s)"
  if [ "$ELAPSED" -ge "$TIMEOUT" ]; then
    echo -e "${RED}❌ Timeout! Traccar não respondeu em ${TIMEOUT}s.${NC}"
    echo "   Verifique os logs: docker compose logs traccar"
    exit 1
  fi
done

echo -e "${GREEN}✅ Traccar API respondendo em http://localhost:8082${NC}"

# ── FASE 5: Reiniciar o Node.js (server.js v3.0) ─────────────────────────────
echo ""
echo -e "${CYAN}━━━ FASE 5: Reiniciando Node.js API (v3.0 — sem TCP) ━━━━━━━━━━${NC}"

cd "$VPS_PATH"
npm install --omit=dev --silent 2>/dev/null

# Reinicia ou inicia o PM2
pm2 restart "$PM2_APP_NAME" 2>/dev/null || \
  pm2 start src/server.js --name "$PM2_APP_NAME" --env production

pm2 save

sleep 3

# Verifica se Node.js está UP
if curl -s -f "http://localhost:${HTTP_PORT}/health" > /dev/null 2>&1; then
  echo -e "${GREEN}✅ Node.js API respondendo em http://localhost:${HTTP_PORT}${NC}"
else
  echo -e "${RED}❌ Node.js API não respondeu. Verifique: pm2 logs${NC}"
  exit 1
fi

# ── FASE 6: Migrar IMEIs existentes para o Traccar ────────────────────────────
echo ""
echo -e "${CYAN}━━━ FASE 6: Migrando IMEIs do banco para o Traccar ━━━━━━━━━━━━${NC}"

MIGRATION_RESULT=$(curl -s -X POST "http://localhost:${HTTP_PORT}/internal/migrate-imeis-to-traccar")
echo "$MIGRATION_RESULT" | python3 -m json.tool 2>/dev/null || echo "$MIGRATION_RESULT"

SUCCEEDED=$(echo "$MIGRATION_RESULT" | grep -o '"succeeded":[0-9]*' | grep -o '[0-9]*' || echo "0")
TOTAL=$(echo "$MIGRATION_RESULT" | grep -o '"total":[0-9]*' | grep -o '[0-9]*' || echo "0")

echo -e "${GREEN}✅ Migração: ${SUCCEEDED}/${TOTAL} IMEIs registrados no Traccar${NC}"

# ── FASE 7: Verificação Final ─────────────────────────────────────────────────
echo ""
echo -e "${CYAN}━━━ FASE 7: Verificação Final ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

echo ""
echo "📊 Status dos containers:"
docker ps --filter "name=traccar" --format "  Container: {{.Names}} | Status: {{.Status}} | Ports: {{.Ports}}"

echo ""
echo "📊 Status PM2:"
pm2 list

echo ""
echo "🔍 Health check completo:"
curl -s "http://localhost:${HTTP_PORT}/health" | python3 -m json.tool 2>/dev/null

echo ""
echo "╔══════════════════════════════════════════════════════════╗"
echo "║   🎉 TRACCAR INSTALADO E CONFIGURADO COM SUCESSO!       ║"
echo "║                                                          ║"
echo "║   Rastreadores → porta TCP 5000 (Traccar)               ║"
echo "║   App Flutter  → porta HTTP 4000 (Node.js)              ║"
echo "║   Traccar API  → porta 8082 (somente localhost)         ║"
echo "║                                                          ║"
echo "║   Logs Traccar: docker compose logs -f traccar          ║"
echo "║   Logs Node.js: pm2 logs server                        ║"
echo "║                                                          ║"
echo "║   ⚠️  IMPORTANTE: Mude a senha padrão do Traccar!       ║"
echo "║   Acesse: http://SEU_IP:8082 (temporariamente)          ║"
echo "║   Depois bloqueie a porta 8082 no firewall!             ║"
echo "╚══════════════════════════════════════════════════════════╝"
