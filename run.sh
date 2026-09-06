#!/bin/bash

# ==========================================
# 🚀 FGA OS - CLI de Inicialização Rápida
# ==========================================

# Resolve a raiz do repo mesmo quando chamado via symlink (~/.local/bin/fgaos)
ROOT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
cd "$ROOT_DIR"
FGAOS_INVOKED_AS="$(basename "$0")"
RESTART_CMD=""

if [ -s "$HOME/.nvm/nvm.sh" ]; then
  source "$HOME/.nvm/nvm.sh"
fi

export PATH="$PATH:$HOME/flutter/bin"
export NODE_OPTIONS="${NODE_OPTIONS:---dns-result-order=ipv4first}"

# shellcheck source=scripts/lib/colors.sh
source "${ROOT_DIR}/scripts/lib/colors.sh"
# shellcheck source=scripts/lib/config.sh
source "${ROOT_DIR}/scripts/lib/config.sh"
# shellcheck source=scripts/lib/state.sh
source "${ROOT_DIR}/scripts/lib/state.sh"
# shellcheck source=scripts/lib/menu.sh
source "${ROOT_DIR}/scripts/lib/menu.sh"
# shellcheck source=scripts/lib/prereqs.sh
source "${ROOT_DIR}/scripts/lib/prereqs.sh"
# shellcheck source=scripts/lib/cleanup.sh
source "${ROOT_DIR}/scripts/lib/cleanup.sh"
# shellcheck source=scripts/lib/flutter.sh
source "${ROOT_DIR}/scripts/lib/flutter.sh"
# shellcheck source=scripts/lib/apk_downloads.sh
source "${ROOT_DIR}/scripts/lib/apk_downloads.sh"
# shellcheck source=scripts/lib/velopack.sh
source "${ROOT_DIR}/scripts/lib/velopack.sh"
# shellcheck source=scripts/lib/vercel.sh
source "${ROOT_DIR}/scripts/lib/vercel.sh"
# shellcheck source=scripts/lib/fitflow.sh
source "${ROOT_DIR}/scripts/lib/fitflow.sh"
# shellcheck source=scripts/lib/grillflow.sh
source "${ROOT_DIR}/scripts/lib/grillflow.sh"
# shellcheck source=scripts/lib/barberflow.sh
source "${ROOT_DIR}/scripts/lib/barberflow.sh"
# shellcheck source=scripts/lib/servidor.sh
source "${ROOT_DIR}/scripts/lib/servidor.sh"
# shellcheck source=scripts/lib/cli.sh
source "${ROOT_DIR}/scripts/lib/cli.sh"

if [ $# -gt 0 ]; then
  parse_cli_args "$@"
  if [ -n "$CLI_MODULE" ]; then
    run_cli_mode
    cli_exit=$?
    handle_post_run_menu
    exit "$cli_exit"
  fi
fi

check_prereqs all || echo -e "${YELLOW}Algumas ferramentas estão ausentes; operações específicas podem falhar.${NC}"
run_interactive_menu
handle_post_run_menu
