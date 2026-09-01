#!/bin/bash

NON_INTERACTIVE=false
CLI_MODULE=""
CLI_ACTION=""
CLI_SLUG=""
CLI_DEVICE=""
CLI_BACKEND=""

show_cli_help() {
  cat <<EOF
FGA OS CLI — uso:

  ./run.sh                          Menu interativo
  ./run.sh -h|--help                Esta ajuda

  ./run.sh <módulo> <ação> [opções]

Módulos:
  servidor, barber, tracker, grillflow, admin, fitflow, pagina

Ações comuns:
  run, deploy, deploy-only, apk, aab, linux, windows, dev

Backend (VPS):
  ./run.sh servidor deploy -y
  ./run.sh servidor deploy --full-setup    # primeira vez / setup completo
  ./run.sh servidor deploy --traccar-setup   # instalar/reinstalar Traccar

FitFlow white label:
  ./run.sh fitflow emulate -s <slug> [--web|--mobile] [--backend local|vps]
  ./run.sh fitflow wl-apk -s <slug> [--backend local|vps]

GrillFlow white label:
  ./run.sh grillflow emulate -s <slug> [--web|--mobile] [--backend local|vps]
  ./run.sh grillflow wl-apk -s <slug> [--backend local|vps]
  ./run.sh grillflow wl-linux -s <slug> [--backend local|vps]
  ./run.sh grillflow wl-windows -s <slug> [--backend local|vps]

Agenda OS white label:
  ./run.sh barber emulate -s <slug> [--web|--mobile] [--backend local|vps]
  ./run.sh barber wl-apk -s <slug> [--backend local|vps]
  ./run.sh barber wl-linux -s <slug> [--backend local|vps]
  ./run.sh barber wl-windows -s <slug> [--backend local|vps]

FitFlow white label desktop:
  ./run.sh fitflow wl-linux -s <slug> [--backend local|vps]
  ./run.sh fitflow wl-windows -s <slug> [--backend local|vps]

Opções:
  -y, --yes              Modo não-interativo (confirmações padrão: não)
  -s, --slug <slug>      Slug da organização FitFlow
  --web                  Emular no navegador
  --mobile, --usb        Emular no celular
  --backend <local|vps>  Backend para FitFlow

Exemplos:
  ./run.sh fitflow deploy -y
  ./run.sh fitflow deploy-only -y   # só republica build/web existente (~20s)
  ./run.sh fitflow apk
  ./run.sh fitflow aab
  ./run.sh grillflow linux
  ./run.sh grillflow windows
  ./run.sh grillflow wl-linux -s bragas --backend vps
  ./run.sh barber run --web
  ./run.sh tracker apk
  ./run.sh pagina dev
EOF
}

parse_cli_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      -y|--yes)
        NON_INTERACTIVE=true
        shift
        ;;
      -h|--help)
        show_cli_help
        exit 0
        ;;
      barber|tracker|grillflow|admin|fitflow|pagina|servidor)
        CLI_MODULE=$1
        shift
        ;;
      run|deploy|deploy-only|apk|aab|linux|windows|dev|emulate|wl-apk|wl-linux|wl-windows)
        CLI_ACTION=$1
        shift
        ;;
      -s|--slug)
        CLI_SLUG=$2
        shift 2
        ;;
      --web)
        CLI_DEVICE=web
        shift
        ;;
      --mobile|--usb)
        CLI_DEVICE=mobile
        shift
        ;;
      --linux)
        CLI_DEVICE=linux
        shift
        ;;
      --windows)
        CLI_DEVICE=windows
        shift
        ;;
      --backend)
        CLI_BACKEND=$2
        shift 2
        ;;
      --local-backend)
        CLI_BACKEND=local
        shift
        ;;
      --vps-backend)
        CLI_BACKEND=vps
        shift
        ;;
      *)
        echo -e "${RED}Argumento desconhecido: $1${NC}"
        show_cli_help
        exit 1
        ;;
    esac
  done
}

run_cli_mode() {
  [ -z "$CLI_MODULE" ] && return 1
  if [ -z "$CLI_ACTION" ]; then
    echo -e "${RED}Informe uma ação. Ex: ./run.sh fitflow emulate -s meu-slug --web${NC}"
    show_cli_help
    return 1
  fi

  local long_running=false

  case "$CLI_MODULE" in
    servidor)
      case "$CLI_ACTION" in
        deploy) deploy_servidor_vps; return $? ;;
        *) echo -e "${RED}Ação inválida para servidor: ${CLI_ACTION}${NC}"; return 1 ;;
      esac
      ;;
    pagina)
      case "$CLI_ACTION" in
        dev) long_running=true; run_pagina_dev ;;
        deploy) deploy_vercel_pagina; return $? ;;
        *) echo -e "${RED}Ação inválida para pagina: ${CLI_ACTION}${NC}"; return 1 ;;
      esac
      ;;
    fitflow)
      case "$CLI_ACTION" in
        run) long_running=true; run_app_module fitflow ;;
        deploy|deploy-only) deploy_vercel_flutter fitflow; return $? ;;
        apk) build_app_apk fitflow; return $? ;;
        aab) build_app_aab fitflow; return $? ;;
        linux) CLI_DEVICE=linux; build_app_desktop fitflow; return $? ;;
        windows) CLI_DEVICE=windows; build_app_desktop fitflow; return $? ;;
        emulate) long_running=true; fitflow_emulate_whitelabel ;;
        wl-apk) fitflow_build_whitelabel_apk; return $? ;;
        wl-linux) fitflow_build_whitelabel_desktop linux; return $? ;;
        wl-windows) fitflow_build_whitelabel_desktop windows; return $? ;;
        *) echo -e "${RED}Ação inválida para fitflow: ${CLI_ACTION}${NC}"; return 1 ;;
      esac
      ;;
    barber|tracker|grillflow|admin)
      case "$CLI_ACTION" in
        run) long_running=true; run_app_module "$CLI_MODULE" ;;
        deploy)
          echo -e "${RED}Deploy Vercel não disponível aqui; use as GitHub Actions.${NC}"
          return 1
          ;;
        apk) build_app_apk "$CLI_MODULE"; return $? ;;
        aab)
          [ "$CLI_MODULE" = "tracker" ] || { echo -e "${RED}AAB só disponível para tracker.${NC}"; return 1; }
          build_app_aab tracker
          return $?
          ;;
        linux) CLI_DEVICE=linux; build_app_desktop "$CLI_MODULE"; return $? ;;
        windows) CLI_DEVICE=windows; build_app_desktop "$CLI_MODULE"; return $? ;;
        emulate)
          if [ "$CLI_MODULE" = "grillflow" ]; then
            long_running=true
            grillflow_emulate_whitelabel
          elif [ "$CLI_MODULE" = "barber" ]; then
            long_running=true
            barberflow_emulate_whitelabel
          else
            echo -e "${RED}emulate WL só disponível para grillflow ou barber.${NC}"
            return 1
          fi
          ;;
        wl-apk)
          if [ "$CLI_MODULE" = "grillflow" ]; then
            grillflow_build_whitelabel_apk
          elif [ "$CLI_MODULE" = "barber" ]; then
            barberflow_build_whitelabel_apk
          else
            echo -e "${RED}wl-apk só disponível para grillflow ou barber.${NC}"
            return 1
          fi
          return $?
          ;;
        wl-linux)
          if [ "$CLI_MODULE" = "grillflow" ]; then
            grillflow_build_whitelabel_desktop linux
          elif [ "$CLI_MODULE" = "barber" ]; then
            barberflow_build_whitelabel_desktop linux
          else
            echo -e "${RED}wl-linux só disponível para grillflow ou barber.${NC}"
            return 1
          fi
          return $?
          ;;
        wl-windows)
          if [ "$CLI_MODULE" = "grillflow" ]; then
            grillflow_build_whitelabel_desktop windows
          elif [ "$CLI_MODULE" = "barber" ]; then
            barberflow_build_whitelabel_desktop windows
          else
            echo -e "${RED}wl-windows só disponível para grillflow ou barber.${NC}"
            return 1
          fi
          return $?
          ;;
        *) echo -e "${RED}Ação inválida: ${CLI_ACTION}${NC}"; return 1 ;;
      esac
      ;;
    *)
      echo -e "${RED}Módulo desconhecido: ${CLI_MODULE}${NC}"
      return 1
      ;;
  esac

  if [ "$long_running" = true ]; then
    return 0
  fi
  return 1
}

handle_post_run_menu() {
  while true; do
    echo -e "\n${RED}${BOLD}⚠️  O aplicativo foi encerrado ou encontrou um erro.${NC}\n"
    echo -e "  ${CYAN}[1]${NC} 🔄 Reiniciar"
    echo -e "  ${CYAN}[2]${NC} 🔙 Menu principal"
    echo -e "  ${RED}[0]${NC} ❌ Sair\n"
    local end_opt
    end_opt=$(read_menu_option "👉 Opção [0-2]: ")

    case "$end_opt" in
      1)
        if [ -n "$RESTART_CMD" ]; then
          eval "$RESTART_CMD"
        else
          echo -e "${RED}Nada configurado para reiniciar.${NC}"
        fi
        ;;
      2)
        cd "${ROOT_DIR}" || true
        exec "$0"
        ;;
      0|*)
        exit 0
        ;;
    esac
  done
}

run_interactive_menu() {
  while true; do
    print_banner
    echo -e "\n${BOLD}Selecione o módulo:${NC}\n"
    echo -e "  ${CYAN}[1]${NC} 📅 Agenda OS"
    echo -e "  ${CYAN}[2]${NC} 🛰️  Sentinela GPS"
    echo -e "  ${CYAN}[3]${NC} 🍔 GrillFlow"
    echo -e "  ${CYAN}[4]${NC} 🏢 FGA Admin"
    echo -e "  ${CYAN}[5]${NC} 🌐 Sites FitFlow (Next.js)"
    echo -e "  ${CYAN}[6]${NC} 🏋️‍♂️ FitFlow"
    echo -e "  ${RED}[0]${NC} ❌ Sair\n"

    local app_option
    app_option=$(read_menu_option "👉 Opção [0-6]: ")
    save_state module "$app_option"

    case "$app_option" in
      1) run_module_menu barber ;;
      2) run_module_menu tracker ;;
      3) run_module_menu grillflow ;;
      4) run_module_menu admin ;;
      5) run_pagina_menu ;;
      6) run_fitflow_menu ;;
      0) echo -e "Saindo..."; exit 0 ;;
      *) echo -e "${RED}Opção inválida.${NC}"; sleep 1 ;;
    esac
  done
}

run_module_menu() {
  local module=$1
  local title=${APP_NAME[$module]}
  local max_opt=3
  [ "$module" = "tracker" ] && max_opt=4
  [ "$module" = "grillflow" ] && max_opt=6
  [ "$module" = "barber" ] && max_opt=6

  clear
  echo -e "\n${BG_CYAN}${BOLD}           ${title}           ${NC}\n"
  echo -e "  ${CYAN}[1]${NC} 📱 Iniciar frontend"
  echo -e "  ${CYAN}[2]${NC} 📦 Build APK"
  if [ "$module" = "tracker" ]; then
    echo -e "  ${CYAN}[3]${NC} 📦 Build AAB"
    echo -e "  ${CYAN}[4]${NC} 💻 Build executável (Linux/Windows)"
  elif [ "$module" = "grillflow" ] || [ "$module" = "barber" ]; then
    echo -e "  ${CYAN}[3]${NC} 🏷️  Build APK white label"
    echo -e "  ${CYAN}[4]${NC} ⚡ Emular white label"
    echo -e "  ${CYAN}[5]${NC} 💻 Build executável (Linux/Windows)"
    echo -e "  ${CYAN}[6]${NC} 🏷️  Build executável white label (Linux/Windows)"
  else
    echo -e "  ${CYAN}[3]${NC} 💻 Build executável (Linux/Windows)"
  fi
  echo -e "  ${RED}[0]${NC} 🔙 Voltar\n"

  local cmd_option
  cmd_option=$(read_menu_option "👉 Opção [0-${max_opt}]: ")

  case "$cmd_option" in
    1) run_app_module "$module"; break ;;
    2) build_app_apk "$module" ;;
    3)
      if [ "$module" = "tracker" ]; then
        build_app_aab tracker
      elif [ "$module" = "grillflow" ]; then
        grillflow_build_whitelabel_apk
      elif [ "$module" = "barber" ]; then
        barberflow_build_whitelabel_apk
      else
        build_app_desktop "$module"
      fi
      ;;
    4)
      if [ "$module" = "tracker" ]; then
        build_app_desktop "$module"
      elif [ "$module" = "grillflow" ]; then
        grillflow_emulate_whitelabel
      elif [ "$module" = "barber" ]; then
        barberflow_emulate_whitelabel
      else
        echo -e "${RED}Opção inválida.${NC}"; sleep 1
      fi
      ;;
    5)
      if [ "$module" = "grillflow" ] || [ "$module" = "barber" ]; then
        build_app_desktop "$module"
      else
        echo -e "${RED}Opção inválida.${NC}"; sleep 1
      fi
      ;;
    6)
      if [ "$module" = "grillflow" ]; then
        grillflow_build_whitelabel_desktop
      elif [ "$module" = "barber" ]; then
        barberflow_build_whitelabel_desktop
      else
        echo -e "${RED}Opção inválida.${NC}"; sleep 1
      fi
      ;;
    0) ;;
    *) echo -e "${RED}Opção inválida.${NC}"; sleep 1 ;;
  esac
}

run_pagina_menu() {
  clear
  echo -e "\n${BG_CYAN}${BOLD}     🌐 Sites FitFlow     ${NC}\n"
  echo -e "  ${CYAN}[1]${NC} 💻 Dev server"
  echo -e "  ${CYAN}[2]${NC} 🚀 Vercel"
  echo -e "  ${RED}[0]${NC} 🔙 Voltar\n"
  local cmd_option
  cmd_option=$(read_menu_option "👉 Opção [0-2]: ")
  case "$cmd_option" in
    1) run_pagina_dev; break ;;
    2) deploy_vercel_pagina ;;
    0) ;;
    *) echo -e "${RED}Opção inválida.${NC}"; sleep 1 ;;
  esac
}

run_fitflow_menu() {
  clear
  echo -e "\n${BG_CYAN}${BOLD}           🏋️‍♂️ FitFlow           ${NC}\n"
  echo -e "  ${CYAN}[1]${NC} 📱 Iniciar frontend"
  echo -e "  ${CYAN}[2]${NC} 🚀 Build + deploy Vercel"
  echo -e "  ${CYAN}[9]${NC} ⚡ Deploy rápido (sem rebuild)"
  echo -e "  ${CYAN}[3]${NC} 📦 Build APK padrão"
  echo -e "  ${CYAN}[4]${NC} 🏷️  Build APK white label"
  echo -e "  ${CYAN}[5]${NC} ⚡ Emular white label"
  echo -e "  ${CYAN}[6]${NC} 📦 Build AAB (Play Store)"
  echo -e "  ${CYAN}[7]${NC} 💻 Build executável (Linux/Windows)"
  echo -e "  ${CYAN}[8]${NC} 🏷️  Build executável white label (Linux/Windows)"
  echo -e "  ${RED}[0]${NC} 🔙 Voltar\n"
  local cmd_option
  cmd_option=$(read_menu_option "👉 Opção [0-9]: ")
  case "$cmd_option" in
    1) run_app_module fitflow; break ;;
    2) deploy_vercel_flutter fitflow ;;
    9) CLI_ACTION=deploy-only; deploy_vercel_flutter fitflow ;;
    3) build_app_apk fitflow ;;
    4) fitflow_build_whitelabel_apk ;;
    5) fitflow_emulate_whitelabel ;;
    6) build_app_aab fitflow ;;
    7) build_app_desktop fitflow ;;
    8) fitflow_build_whitelabel_desktop ;;
    0) ;;
    *) echo -e "${RED}Opção inválida.${NC}"; sleep 1 ;;
  esac
}
