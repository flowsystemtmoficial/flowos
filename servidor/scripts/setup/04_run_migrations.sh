#!/bin/bash
# ============================================================
# ETAPA 4: Aplicar Schemas Prisma nos 4 bancos
# FlowOS VPS Setup
#
# Executar APÓS 02_setup_postgres.sh estar completo
# ============================================================
set -e

VPS_PATH="/root/servidor_tcp"
CREDENTIALS_FILE="/root/.flowos_credentials"

echo ""
echo "╔══════════════════════════════════════════════════════╗"
echo "║   ETAPA 4: Aplicando Schemas Prisma                 ║"
echo "╚══════════════════════════════════════════════════════╝"

# ── 1. Carregar credenciais ───────────────────────────────────────────────────
if [ ! -f "$CREDENTIALS_FILE" ]; then
  echo "❌ Arquivo de credenciais não encontrado: $CREDENTIALS_FILE"
  echo "   Execute primeiro: bash $VPS_PATH/scripts/03_generate_env.sh"
  exit 1
fi

source "$CREDENTIALS_FILE"

if [ -z "$GUARDIAN_DATABASE_URL" ]; then
  echo "❌ GUARDIAN_DATABASE_URL não encontrada no arquivo de credenciais."
  echo "   O arquivo de credenciais pode ser antigo. Delete-o e rode 03_generate_env.sh novamente:"
  echo "   rm $CREDENTIALS_FILE && bash $VPS_PATH/scripts/03_generate_env.sh"
  exit 1
fi

echo "✅ Credenciais carregadas"
echo "   DB User: $FLOWOS_DB_USER"

# ── 2. Verificar container PostgreSQL ────────────────────────────────────────
echo ""
echo "🔍 Verificando se PostgreSQL está rodando..."

if ! docker ps --format '{{.Names}}' | grep -q "^flowos-postgres$"; then
  echo "❌ Container flowos-postgres NÃO está rodando!"
  echo "   Execute: bash $VPS_PATH/scripts/02_setup_postgres.sh"
  exit 1
fi

# Aguarda healthcheck do Docker (mais confiável que testar psql diretamente)
echo -n "   Aguardando container ficar healthy..."
for i in $(seq 1 20); do
  STATUS=$(docker inspect --format='{{.State.Health.Status}}' flowos-postgres 2>/dev/null || echo "none")
  if [ "$STATUS" = "healthy" ]; then
    echo " OK"
    break
  fi
  echo -n "."
  sleep 3
done

echo "✅ PostgreSQL está saudável"

# ── 3. Instalar Prisma CLI ────────────────────────────────────────────────────
echo ""
echo "📦 Instalando Prisma CLI..."
cd "$VPS_PATH/prisma"
npm install --silent
echo "✅ Prisma CLI instalado"

# ── 4. Aplicar schemas com DATABASE_URL inline ───────────────────────────────
echo ""
echo "🗄️  Aplicando schema: db_guardian..."
GUARDIAN_DATABASE_URL="$GUARDIAN_DATABASE_URL" \
  npx prisma db push --schema="$VPS_PATH/prisma/guardian/schema.prisma" --accept-data-loss
echo "✅ db_guardian OK"

echo ""
echo "🗄️  Aplicando schema: db_grillflow..."
GRILLFLOW_DATABASE_URL="$GRILLFLOW_DATABASE_URL" \
  npx prisma db push --schema="$VPS_PATH/prisma/grillflow/schema.prisma" --accept-data-loss
echo "✅ db_grillflow OK"

echo ""
echo "🗄️  Aplicando schema: db_barberflow..."
BARBERFLOW_DATABASE_URL="$BARBERFLOW_DATABASE_URL" \
  npx prisma db push --schema="$VPS_PATH/prisma/barberflow/schema.prisma" --accept-data-loss
echo "✅ db_barberflow OK"

echo ""
echo "🗄️  Aplicando schema: db_fitflow..."
FITFLOW_DATABASE_URL="$FITFLOW_DATABASE_URL" \
  npx prisma db push --schema="$VPS_PATH/prisma/fitflow/schema.prisma" --accept-data-loss
echo "✅ db_fitflow OK"

echo ""
echo "🗄️  Garantindo o banco db_autoflow..."
# Sem "prisma db push": o schema Prisma cobre só parte das tabelas e o
# --accept-data-loss apagaria as demais. A API cria as tabelas ao subir.
if ! docker exec flowos-postgres psql -U "$FLOWOS_DB_USER" -d postgres -tAc \
  "SELECT 1 FROM pg_database WHERE datname = 'db_autoflow'" | grep -q 1; then
  docker exec flowos-postgres createdb -U "$FLOWOS_DB_USER" db_autoflow
fi
echo "✅ db_autoflow OK"

# ── 5. Aplicar migração PostGIS em gt_history ────────────────────────────────
echo ""
echo "🌍 Aplicando coluna PostGIS em gt_history..."
docker exec -i flowos-postgres psql -U "$FLOWOS_DB_USER" -d db_guardian \
  < "$VPS_PATH/prisma/guardian/add_postgis_column.sql"
echo "✅ Coluna location GEOMETRY(Point, 4326) criada"

# ── 6. Resumo das tabelas ─────────────────────────────────────────────────────
echo ""
echo "═══════════════════════════════════════════════════════"
echo "  TABELAS CRIADAS NO db_guardian:"
docker exec flowos-postgres psql -U "$FLOWOS_DB_USER" -d db_guardian \
  -c "\dt" 2>/dev/null | grep -v "^$"
echo ""
echo "  TABELAS CRIADAS NO db_grillflow:"
docker exec flowos-postgres psql -U "$FLOWOS_DB_USER" -d db_grillflow \
  -c "\dt" 2>/dev/null | grep -v "^$"
echo "═══════════════════════════════════════════════════════"
echo "✅ ETAPA 4 CONCLUÍDA — Todos os schemas aplicados!"
