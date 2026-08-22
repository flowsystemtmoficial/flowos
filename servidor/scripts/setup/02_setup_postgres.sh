#!/bin/bash
# ============================================================
# ETAPA 2: PostgreSQL + PostGIS via Docker
# FlowOS VPS Setup | 4 Bancos Isolados
# ============================================================
set -e

# ── Configurações ─────────────────────────────────────────────────────────────
CONTAINER_NAME="flowos-postgres"
PG_VERSION="postgis/postgis:15-3.4"
PG_DATA_DIR="/root/postgres_data"
PG_PORT="5432"

# Carrega variáveis do arquivo de credenciais se existir
if [ -f "/root/.flowos_credentials" ]; then
  source /root/.flowos_credentials
fi

# Garante que as variáveis de credenciais estão definidas
if [ -z "$FLOWOS_DB_USER" ] || [ -z "$FLOWOS_DB_PASSWORD" ]; then
  echo "❌ Variáveis FLOWOS_DB_USER e FLOWOS_DB_PASSWORD não encontradas."
  echo "   Execute 03_generate_env.sh primeiro ou defina as variáveis."
  exit 1
fi

echo ""
echo "╔══════════════════════════════════════════════════════╗"
echo "║   ETAPA 2: PostgreSQL + PostGIS (Docker)            ║"
echo "╚══════════════════════════════════════════════════════╝"
echo "  Usuário:   $FLOWOS_DB_USER"
echo "  Container: $CONTAINER_NAME"
echo "  Imagem:    $PG_VERSION"
echo "  Dados:     $PG_DATA_DIR"
echo ""

# ── 1. Instalar Docker se ausente ────────────────────────────────────────────
if ! command -v docker &> /dev/null; then
  echo "🐳 Docker não encontrado. Instalando..."
  apt-get update -qq
  apt-get install -y -qq apt-transport-https ca-certificates curl gnupg lsb-release

  curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /usr/share/keyrings/docker-archive-keyring.gpg

  echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] \
    https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | \
    tee /etc/apt/sources.list.d/docker.list > /dev/null

  apt-get update -qq
  apt-get install -y -qq docker-ce docker-ce-cli containerd.io

  systemctl enable docker
  systemctl start docker
  echo "✅ Docker instalado e iniciado"
else
  echo "✅ Docker já instalado: $(docker --version)"
fi

# ── 2. Criar diretório de dados persistentes ─────────────────────────────────
mkdir -p "$PG_DATA_DIR"
echo "✅ Diretório de dados: $PG_DATA_DIR"

# ── 3. Detectar RAM e calcular shared_buffers ─────────────────────────────────
TOTAL_RAM_KB=$(grep MemTotal /proc/meminfo | awk '{print $2}')
TOTAL_RAM_MB=$((TOTAL_RAM_KB / 1024))
SHARED_BUFFERS_MB=$((TOTAL_RAM_MB / 4))  # 25% da RAM
EFFECTIVE_CACHE_MB=$((TOTAL_RAM_MB * 3 / 4))  # 75% da RAM

echo "🖥️  RAM Total:          ${TOTAL_RAM_MB}MB"
echo "🔧 shared_buffers:     ${SHARED_BUFFERS_MB}MB (25%)"
echo "🔧 effective_cache:    ${EFFECTIVE_CACHE_MB}MB (75%)"

# ── 4. Parar e remover container antigo se existir ───────────────────────────
if docker ps -a --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
  echo ""
  echo "⚠️  Container '$CONTAINER_NAME' já existe. Parando e recriando..."
  docker stop "$CONTAINER_NAME" 2>/dev/null || true
  docker rm "$CONTAINER_NAME" 2>/dev/null || true
fi

# ── 5. Subir container PostgreSQL + PostGIS ──────────────────────────────────
echo ""
echo "🐳 Iniciando container PostgreSQL + PostGIS..."
docker run -d \
  --name "$CONTAINER_NAME" \
  --restart always \
  -e POSTGRES_USER="$FLOWOS_DB_USER" \
  -e POSTGRES_PASSWORD="$FLOWOS_DB_PASSWORD" \
  -e POSTGRES_DB="postgres" \
  -e PGDATA="/var/lib/postgresql/data/pgdata" \
  -v "${PG_DATA_DIR}:/var/lib/postgresql/data" \
  -p "127.0.0.1:${PG_PORT}:5432" \
  --health-cmd="pg_isready -U $FLOWOS_DB_USER" \
  --health-interval=5s \
  --health-timeout=5s \
  --health-retries=10 \
  "$PG_VERSION"

echo "⏳ Aguardando PostgreSQL ficar saudável (até 90s)..."
MAX_WAIT=90
WAIT=0
# Aguarda pg_isready E uma conexão real funcionar
until docker exec "$CONTAINER_NAME" psql -U "$FLOWOS_DB_USER" -d postgres -c "SELECT 1" &>/dev/null; do
  if [ $WAIT -ge $MAX_WAIT ]; then
    echo "❌ Timeout esperando PostgreSQL. Verifique: docker logs $CONTAINER_NAME"
    exit 1
  fi
  sleep 3
  WAIT=$((WAIT + 3))
  echo -n "."
done
echo ""
echo "✅ PostgreSQL está saudável!"

# ── 6. Criar os 4 bancos isolados ────────────────────────────────────────────
echo ""
echo "🗄️  Criando os 4 bancos de dados do FlowOS..."

create_db() {
  local DB=$1
  # Especifica -d postgres para evitar erro 'database flowos_user does not exist'
  if docker exec "$CONTAINER_NAME" psql -U "$FLOWOS_DB_USER" -d postgres -lqt 2>/dev/null | cut -d '|' -f 1 | grep -qw "$DB"; then
    echo "  ✅ Banco '$DB' já existe — pulando"
  else
    docker exec "$CONTAINER_NAME" psql -U "$FLOWOS_DB_USER" -d postgres \
      -c "CREATE DATABASE $DB WITH ENCODING='UTF8';" 2>/dev/null && \
      echo "  ✅ Banco '$DB' criado" || \
      echo "  ⚠️  Banco '$DB' — verifique manualmente"
  fi
}

create_db "db_grillflow"
create_db "db_barberflow"
create_db "db_fitflow"
create_db "db_guardian"

# ── 7. Instalar extensões em cada banco ──────────────────────────────────────
echo ""
echo "🔌 Instalando extensões..."

# uuid-ossp em todos os bancos (-d especificado explicitamente)
for DB in db_grillflow db_barberflow db_fitflow db_guardian; do
  docker exec "$CONTAINER_NAME" psql -U "$FLOWOS_DB_USER" -d "$DB" \
    -c 'CREATE EXTENSION IF NOT EXISTS "uuid-ossp";' > /dev/null 2>&1 \
    && echo "  ✅ uuid-ossp instalado em $DB" \
    || echo "  ⚠️  uuid-ossp em $DB — verifique"
done

# PostGIS APENAS no db_guardian (geolocalização dos rastreadores J16)
docker exec "$CONTAINER_NAME" psql -U "$FLOWOS_DB_USER" -d "db_guardian" \
  -c 'CREATE EXTENSION IF NOT EXISTS postgis;' > /dev/null 2>&1
docker exec "$CONTAINER_NAME" psql -U "$FLOWOS_DB_USER" -d "db_guardian" \
  -c 'CREATE EXTENSION IF NOT EXISTS postgis_topology;' > /dev/null 2>&1
docker exec "$CONTAINER_NAME" psql -U "$FLOWOS_DB_USER" -d "db_guardian" \
  -c 'CREATE EXTENSION IF NOT EXISTS pg_trgm;' > /dev/null 2>&1
echo "  ✅ PostGIS + Topology + pg_trgm instalados em db_guardian"

# ── 8. Otimizar postgresql.conf ──────────────────────────────────────────────
echo ""
echo "⚙️  Aplicando configurações de performance no PostgreSQL..."

docker exec "$CONTAINER_NAME" psql -U "$FLOWOS_DB_USER" -d postgres -c "
  ALTER SYSTEM SET shared_buffers = '${SHARED_BUFFERS_MB}MB';
  ALTER SYSTEM SET effective_cache_size = '${EFFECTIVE_CACHE_MB}MB';
  ALTER SYSTEM SET work_mem = '16MB';
  ALTER SYSTEM SET maintenance_work_mem = '128MB';
  ALTER SYSTEM SET max_connections = 100;
  ALTER SYSTEM SET checkpoint_completion_target = 0.9;
  ALTER SYSTEM SET wal_buffers = '16MB';
  ALTER SYSTEM SET default_statistics_target = 100;
  ALTER SYSTEM SET random_page_cost = 1.1;
  ALTER SYSTEM SET effective_io_concurrency = 200;
  ALTER SYSTEM SET log_min_duration_statement = 1000;
  ALTER SYSTEM SET log_timezone = 'America/Sao_Paulo';
  ALTER SYSTEM SET timezone = 'America/Sao_Paulo';
" > /dev/null 2>&1

echo "✅ Configurações aplicadas"

# ── 9. Reiniciar para aplicar configurações ──────────────────────────────────
docker restart "$CONTAINER_NAME" > /dev/null
sleep 5
echo "✅ Container reiniciado com novas configurações"

# ── 10. Garantir que firewall NÃO expõe PostgreSQL externamente ──────────────
echo ""
echo "🔒 Verificando firewall..."
if command -v ufw &> /dev/null; then
  # A porta 5432 está mapeada para 127.0.0.1 APENAS — não precisa bloquear no ufw
  echo "✅ PostgreSQL vinculado a 127.0.0.1 apenas — não exposto externamente"
fi

# ── Resumo Final ──────────────────────────────────────────────────────────────
echo ""
echo "═══════════════════════════════════════════════════════"
echo "  BANCOS CRIADOS:"
docker exec "$CONTAINER_NAME" psql -U "$FLOWOS_DB_USER" -d postgres -c "\l" | grep -E "db_grillflow|db_barberflow|db_fitflow|db_guardian"
echo ""
echo "  PostGIS no db_guardian:"
docker exec "$CONTAINER_NAME" psql -U "$FLOWOS_DB_USER" -d db_guardian \
  -c "SELECT name, default_version FROM pg_available_extensions WHERE name LIKE 'postgis%' AND installed_version IS NOT NULL;" 2>/dev/null
echo "═══════════════════════════════════════════════════════"
echo "✅ ETAPA 2 CONCLUÍDA"
