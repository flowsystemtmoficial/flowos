#!/bin/bash
# ============================================================
# ETAPA 3: Geração de Credenciais e Variáveis de Ambiente
# FlowOS VPS Setup — Executar ANTES do setup_postgres.sh
# ============================================================

echo ""
echo "╔══════════════════════════════════════════════════════╗"
echo "║   ETAPA 3: Gerando Credenciais Seguras              ║"
echo "╚══════════════════════════════════════════════════════╝"

CREDENTIALS_FILE="/root/.flowos_credentials"
DB_HOST="localhost"
DB_PORT="5432"

# ── 1. Verificar se credenciais já existem ───────────────────────────────────
if [ -f "$CREDENTIALS_FILE" ]; then
  echo "⚠️  Arquivo de credenciais já existe em $CREDENTIALS_FILE"
  echo "   Usando credenciais existentes..."
  source "$CREDENTIALS_FILE"
  echo "  Usuário: $FLOWOS_DB_USER"
  echo "  (Senha não exibida por segurança)"
else
  # ── 2. Gerar senha forte (28 chars alfanuméricos) ─────────────────────────
  FLOWOS_DB_USER="flowos_user"
  FLOWOS_DB_PASSWORD=$(openssl rand -base64 32 | tr -dc 'a-zA-Z0-9' | head -c 28)
fi

# ── 3. Montar strings de conexão completas ────────────────────────────────────
GUARDIAN_DATABASE_URL="postgresql://${FLOWOS_DB_USER}:${FLOWOS_DB_PASSWORD}@${DB_HOST}:${DB_PORT}/db_guardian?schema=public"
GRILLFLOW_DATABASE_URL="postgresql://${FLOWOS_DB_USER}:${FLOWOS_DB_PASSWORD}@${DB_HOST}:${DB_PORT}/db_grillflow?schema=public"
BARBERFLOW_DATABASE_URL="postgresql://${FLOWOS_DB_USER}:${FLOWOS_DB_PASSWORD}@${DB_HOST}:${DB_PORT}/db_barberflow?schema=public"
FITFLOW_DATABASE_URL="postgresql://${FLOWOS_DB_USER}:${FLOWOS_DB_PASSWORD}@${DB_HOST}:${DB_PORT}/db_fitflow?schema=public"

# ── 4. Salvar TODAS as variáveis no arquivo de credenciais ────────────────────
# (inclui DATABASE_URLs para que o Prisma possa usá-las ao ser sourced)
cat > "$CREDENTIALS_FILE" << EOF
# FlowOS Database Credentials — GERADO AUTOMATICAMENTE
# Gerado em: $(date)
# ATENÇÃO: NÃO COMMITAR ESTE ARQUIVO!

export FLOWOS_DB_USER="${FLOWOS_DB_USER}"
export FLOWOS_DB_PASSWORD="${FLOWOS_DB_PASSWORD}"

export GUARDIAN_DATABASE_URL="${GUARDIAN_DATABASE_URL}"
export GRILLFLOW_DATABASE_URL="${GRILLFLOW_DATABASE_URL}"
export BARBERFLOW_DATABASE_URL="${BARBERFLOW_DATABASE_URL}"
export FITFLOW_DATABASE_URL="${FITFLOW_DATABASE_URL}"
EOF
chmod 600 "$CREDENTIALS_FILE"
echo "✅ Credenciais e DATABASE_URLs salvas em $CREDENTIALS_FILE"

# ── 5. Escrever arquivo .env no servidor TCP ──────────────────────────────────
ENV_FILE="/root/servidor_tcp/.env"
mkdir -p /root/servidor_tcp

cat > "$ENV_FILE" << EOF
# ============================================================
# FlowOS — Servidor TCP + API Guardian
# Gerado automaticamente em: $(date)
# NUNCA commitar este arquivo!
# ============================================================

# ── Servidor TCP ─────────────────────────────────────────────
TCP_PORT=5000
HTTP_PORT=4000

# ── Banco de Dados — Sentinela GPS ───────────────────────────
GUARDIAN_DATABASE_URL="${GUARDIAN_DATABASE_URL}"

# ── Bancos de Dados — Outros Ecossistemas ────────────────────
GRILLFLOW_DATABASE_URL="${GRILLFLOW_DATABASE_URL}"
BARBERFLOW_DATABASE_URL="${BARBERFLOW_DATABASE_URL}"
FITFLOW_DATABASE_URL="${FITFLOW_DATABASE_URL}"

# ── Pool de Conexão ───────────────────────────────────────────
DB_POOL_MAX=20
DB_POOL_IDLE_TIMEOUT=30000
DB_POOL_CONNECTION_TIMEOUT=2000

# ── GPS Drift Threshold ───────────────────────────────────────
# Limite de velocidade mínima para filtrar drift do GPS (padrão: 22)
GPS_DRIFT_SPEED_THRESHOLD=22
EOF
chmod 600 "$ENV_FILE"
echo "✅ Arquivo .env criado em $ENV_FILE"

# ── 6. Exibir credenciais para configuração dos apps ─────────────────────────
echo ""
echo "╔══════════════════════════════════════════════════════════════════════════╗"
echo "║              🔑 CREDENCIAIS GERADAS — ANOTE AGORA!                     ║"
echo "╠══════════════════════════════════════════════════════════════════════════╣"
echo "║"
echo "║  DB USER:     $FLOWOS_DB_USER"
echo "║  DB PASSWORD: $FLOWOS_DB_PASSWORD"
echo "║"
echo "╠══════════════════════════════════════════════════════════════════════════╣"
echo "║  STRINGS DE CONEXÃO:"
echo "║"
echo "║  Guardian (Rastreadores):"
echo "║  $GUARDIAN_DATABASE_URL"
echo "║"
echo "║  GrillFlow (Restaurante):"
echo "║  $GRILLFLOW_DATABASE_URL"
echo "║"
echo "║  BarberFlow (Barbearia):"
echo "║  $BARBERFLOW_DATABASE_URL"
echo "║"
echo "║  FitFlow (Academia):"
echo "║  $FITFLOW_DATABASE_URL"
echo "║"
echo "╠══════════════════════════════════════════════════════════════════════════╣"
echo "║  ⚠️  Adicione estas strings nos .env dos apps Flutter e Next.js!       ║"
echo "╚══════════════════════════════════════════════════════════════════════════╝"
echo ""
echo "✅ ETAPA 3 CONCLUÍDA"
