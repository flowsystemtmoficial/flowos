#!/bin/bash

# ==========================================
# backup_postgres.sh — SentinelaGPS
# Backup diário do Postgres para o GDrive
# ==========================================

# Configurações
BACKUP_DIR="/root/backups"
DB_CONTAINER="flowos-postgres"
DB_USER="guardian"
DB_NAME="db_guardian"
DATE=$(date +%Y-%m-%d_%H-%M-%S)
FILENAME="backup_db_guardian_${DATE}.sql.gz"
REMOTE_NAME="gdrive"
REMOTE_DIR="FlowOS_Backups"

echo "=== INICIANDO BACKUP DO POSTGRESQL ==="
mkdir -p "$BACKUP_DIR"

# 1. Executa o dump de dentro do container Docker
echo "[1/3] Gerando Dump do banco..."
docker exec -t "$DB_CONTAINER" pg_dump -U "$DB_USER" "$DB_NAME" | gzip > "$BACKUP_DIR/$FILENAME"

if [ $? -ne 0 ]; then
  echo "❌ Erro ao gerar o Dump do banco!"
  exit 1
fi
echo "✅ Dump gerado com sucesso: $FILENAME"

# 2. Envia para o Google Drive via Rclone
echo "[2/3] Enviando para o Google Drive..."
rclone copy "$BACKUP_DIR/$FILENAME" "${REMOTE_NAME}:${REMOTE_DIR}"

if [ $? -ne 0 ]; then
  echo "❌ Erro ao enviar para o Google Drive!"
  exit 1
fi
echo "✅ Enviado para o Google Drive com sucesso!"

# 3. Limpa backups locais antigos (mais de 7 dias)
echo "[3/3] Limpando backups locais antigos..."
find "$BACKUP_DIR" -type f -name "backup_db_guardian_*.sql.gz" -mtime +7 -delete
echo "✅ Limpeza concluída!"

echo "=== BACKUP FINALIZADO COM SUCESSO ==="
