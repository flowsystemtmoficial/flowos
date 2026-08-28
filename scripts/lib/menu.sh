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
