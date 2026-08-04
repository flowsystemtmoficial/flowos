#!/bin/bash
# ============================================================
# ETAPA 1: Proteção de Memória — Criação do Swap de 2GB
# FlowOS VPS Setup | GuardianTracker360
# ============================================================
set -e

echo ""
echo "╔══════════════════════════════════════════════════╗"
echo "║   ETAPA 1: Configurando Swap de 2GB             ║"
echo "╚══════════════════════════════════════════════════╝"

# ── 1. Verificar se já existe swap ativo ──────────────────────────────────────
SWAP_ACTIVE=$(swapon --show 2>/dev/null | wc -l)

if [ "$SWAP_ACTIVE" -gt 0 ]; then
  echo "✅ Swap já está ativo:"
  swapon --show
  echo "   Pulando criação de swap."
else
  echo "⚠️  Nenhum swap encontrado. Criando /swapfile de 2GB..."

  # Cria o arquivo de swap (fallocate é mais rápido que dd)
  if command -v fallocate &> /dev/null; then
    fallocate -l 2G /swapfile
  else
    dd if=/dev/zero of=/swapfile bs=1M count=2048 status=progress
  fi

  # Permissões corretas (apenas root pode ler)
  chmod 600 /swapfile

  # Formata e ativa
  mkswap /swapfile
  swapon /swapfile

  # Persiste no fstab para sobreviver reboots
  if ! grep -q "/swapfile" /etc/fstab; then
    echo "/swapfile none swap sw 0 0" >> /etc/fstab
    echo "✅ /swapfile adicionado ao /etc/fstab"
  fi

  echo "✅ Swap de 2GB ativado com sucesso!"
  swapon --show
fi

# ── 2. Ajustar swappiness para 10 ────────────────────────────────────────────
CURRENT_SWAPPINESS=$(cat /proc/sys/vm/swappiness)
echo ""
echo "🔧 swappiness atual: ${CURRENT_SWAPPINESS}"

if [ "$CURRENT_SWAPPINESS" -ne 10 ]; then
  sysctl vm.swappiness=10

  # Persiste no sysctl.conf
  if grep -q "^vm.swappiness" /etc/sysctl.conf; then
    sed -i 's/^vm.swappiness.*/vm.swappiness=10/' /etc/sysctl.conf
  else
    echo "vm.swappiness=10" >> /etc/sysctl.conf
  fi

  sysctl -p
  echo "✅ swappiness configurado para 10 (PostgreSQL friendly)"
else
  echo "✅ swappiness já está em 10"
fi

# ── 3. Ajustar cache pressure ─────────────────────────────────────────────────
if ! grep -q "^vm.vfs_cache_pressure" /etc/sysctl.conf; then
  echo "vm.vfs_cache_pressure=50" >> /etc/sysctl.conf
  sysctl vm.vfs_cache_pressure=50
  echo "✅ vfs_cache_pressure configurado para 50"
fi

# ── Resumo ────────────────────────────────────────────────────────────────────
echo ""
echo "═══════════════ STATUS DE MEMÓRIA ═══════════════"
free -h
echo ""
echo "  swappiness   = $(cat /proc/sys/vm/swappiness)"
echo "  cache_pressure = $(cat /proc/sys/vm/vfs_cache_pressure)"
echo "═════════════════════════════════════════════════"
echo "✅ ETAPA 1 CONCLUÍDA"
