#!/bin/bash

confirm() {
  local prompt=$1
  local default=${2:-n}
  if [ "$NON_INTERACTIVE" = true ]; then
    [ "$default" = "y" ]
    return $?
  fi
  local hint="[s/N]"
  [ "$default" = "y" ] && hint="[S/n]"
  read -p "$(echo -e "${YELLOW}${prompt} ${hint}: ${NC}")" answer
  answer=${answer:-$default}
  [[ "$answer" =~ ^[sSyY]$ ]]
}

pause_menu() {
  if [ "$NON_INTERACTIVE" = true ]; then
    return 0
  fi
  read -p "Pressione [Enter] para continuar..."
}

# Após falha de build: [1] reinicia, [2] volta, [0] sai.
# Return 0 = usuário quer retry; 1 = não retry (seguir fluxo / menu).
offer_retry_build() {
  if [ "$NON_INTERACTIVE" = true ]; then
    return 1
  fi

  while true; do
    echo -e "\n${RED}${BOLD}Build falhou.${NC}\n"
    echo -e "  ${CYAN}[1]${NC} 🔄 Reiniciar build"
    echo -e "  ${CYAN}[2]${NC} 🔙 Continuar"
    echo -e "  ${RED}[0]${NC} ❌ Sair\n"
    local opt
    opt=$(read_menu_option "👉 Opção [0-2]: ")
    case "$opt" in
      1) return 0 ;;
      2|"") return 1 ;;
      0) exit 0 ;;
      *) echo -e "${RED}Opção inválida.${NC}" ;;
    esac
  done
}

print_banner() {
  clear
  echo -e "${CYAN}${BOLD}"
  echo '    ______ _____          ___  _____'
  echo '   |  ____|  __ \        / _ \/ ____|'
  echo '   | |__  | |  | |______| | | \___ \ '
  echo '   |  __| | |  | |______| | | |___) |'
  echo '   | |    | |__| |      | |_| |____/ '
  echo '   |_|     \____/        \___/       '
  echo -e "${NC}"
  echo -e "${BG_CYAN}${BOLD}                                          ${NC}"
  echo -e "${BG_CYAN}${BOLD}      🚀 FGA OS CLI Runner - v3.0         ${NC}"
  echo -e "${BG_CYAN}${BOLD}                                          ${NC}"
}

read_menu_option() {
  local prompt=$1
  read -p "$prompt" REPLY
  echo "$REPLY"
}
