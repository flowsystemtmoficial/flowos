#!/bin/bash

NON_INTERACTIVE=false
CLI_MODULE=""
CLI_ACTION=""
CLI_SLUG=""
CLI_DEVICE=""
CLI_BACKEND=""
SHOW_POST_RUN_MENU=false

fgaos_cli_cmd() {
  echo "${FGAOS_INVOKED_AS:-fgaos}"
}

install_fgaos_cli() {
  local bin_dir="${HOME}/.local/bin"
  local target="${bin_dir}/fgaos"
  local source_script
  source_script="$(readlink -f "${ROOT_DIR}/run.sh")"

  mkdir -p "$bin_dir"
  ln -sfn "$source_script" "$target"

  echo -e "${GREEN}Instalado: ${target} → ${source_script}${NC}"
  if ! echo ":${PATH}:" | grep -q ":${bin_dir}:"; then
    echo -e "${YELLOW}Adicione ao PATH e reabra o terminal:${NC}"
    echo "  export PATH=\"\$HOME/.local/bin:\$PATH\""
  else
    echo -e "${CYAN}Teste em qualquer pasta: fgaos -h${NC}"
  fi
}

uninstall_fgaos_cli() {
  local target="${HOME}/.local/bin/fgaos"
  if [ -L "$target" ] || [ -e "$target" ]; then
    rm -f "$target"
    echo -e "${GREEN}Removido: ${target}${NC}"
  else
    echo -e "${YELLOW}Nada para remover em ${target}${NC}"
  fi
}

show_cli_help() {
  local cmd
  cmd="$(fgaos_cli_cmd)"
  cat <<EOF
FGA OS CLI — uso:

  ${cmd}                          Menu interativo
  ${cmd} -h|--help                Esta ajuda
  ${cmd} install                  Instala 'fgaos' no PATH (~/.local/bin)
  ${cmd} uninstall                Remove 'fgaos' do PATH

  ${cmd} <módulo> <ação> [opções]

Módulos:
  servidor, barber, tracker, grillflow, admin, fitflow, pagina, all

Ações comuns:
  run, deploy, deploy-only, apk, aab, linux, windows, dev

Backend (VPS):
  ${cmd} servidor deploy -y
  ${cmd} servidor deploy --full-setup    # primeira vez / setup completo
  ${cmd} servidor deploy --traccar-setup   # instalar/reinstalar Traccar

Deploy completo:
  ${cmd} all deploy -y                   # VPS + todos os PWAs/Vercel + pagina

FitFlow white label:
  ${cmd} fitflow emulate -s <slug> [--web|--mobile] [--backend local|vps]
  ${cmd} fitflow wl-apk -s <slug> [--backend local|vps]   # build + /baixar + OTA

GrillFlow white label:
  ${cmd} grillflow emulate -s <slug> [--web|--mobile] [--backend local|vps]
  ${cmd} grillflow wl-apk -s <slug> [--backend local|vps]   # build + /baixar + OTA
  ${cmd} grillflow wl-linux -s <slug> [--backend local|vps]
  ${cmd} grillflow wl-windows -s <slug> [--backend local|vps]
  ${cmd} grillflow wl-velopack -s <slug> [--backend local|vps]   # Windows+Velopack (host Windows)
  ${cmd} grillflow release-win -s <slug> [--backend local|vps]   # alias de wl-velopack
  ${cmd} grillflow velopack-publish -s <slug>                   # só sobe Releases já empacotados

  Windows (duplo clique): scripts/windows/release-velopack.bat [slug]
                          scripts/windows/Bragas-Velopack.bat

Agenda OS white label:
  ${cmd} barber emulate -s <slug> [--web|--mobile] [--backend local|vps]
  ${cmd} barber wl-apk -s <slug> [--backend local|vps]   # build + /baixar + OTA
  ${cmd} barber wl-linux -s <slug> [--backend local|vps]
  ${cmd} barber wl-windows -s <slug> [--backend local|vps]

FitFlow white label desktop:
  ${cmd} fitflow wl-linux -s <slug> [--backend local|vps]
  ${cmd} fitflow wl-windows -s <slug> [--backend local|vps]

Opções:
  -y, --yes              Modo não-interativo (confirmações padrão: não)
  -s, --slug <slug>      Slug da organização FitFlow
  --web                  Emular no navegador
  --mobile, --usb        Emular no celular
  --backend <local|vps>  Backend para FitFlow

Exemplos:
  ${cmd} all deploy -y
  ${cmd} fitflow deploy -y
  ${cmd} fitflow deploy-only -y   # só republica build/web existente (~20s)
  ${cmd} admin deploy -y
  ${cmd} admin deploy-only -y     # FGA Admin sem rebuild
  ${cmd} barber deploy -y
  ${cmd} tracker deploy -y
  ${cmd} grillflow deploy -y
  ${cmd} fitflow apk
  ${cmd} fitflow aab
  ${cmd} grillflow linux
  ${cmd} grillflow windows
  ${cmd} grillflow wl-linux -s bragas --backend vps
  ${cmd} barber run --web
  ${cmd} tracker apk
  ${cmd} pagina dev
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
      install|self-install)
        install_fgaos_cli
        exit $?
        ;;
      uninstall|self-uninstall)
        uninstall_fgaos_cli
        exit $?
        ;;
      barber|tracker|grillflow|admin|fitflow|pagina|servidor|all)
        CLI_MODULE=$1
        shift
        ;;
      run|deploy|deploy-only|apk|aab|linux|windows|dev|emulate|wl-apk|wl-linux|wl-windows|wl-velopack|velopack-publish|release-win)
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

mark_post_run_menu() {
  SHOW_POST_RUN_MENU=true
}

run_cli_mode() {
  [ -z "$CLI_MODULE" ] && return 1
  if [ -z "$CLI_ACTION" ]; then
    echo -e "${RED}Informe uma ação. Ex: $(fgaos_cli_cmd) fitflow emulate -s meu-slug --web${NC}"
    show_cli_help
    return 1
  fi

  local rc=0

  case "$CLI_MODULE" in
    all)
      case "$CLI_ACTION" in
        deploy) deploy_all_ecosystem; return $? ;;
        *) echo -e "${RED}Ação inválida para all: ${CLI_ACTION} (use: deploy)${NC}"; return 1 ;;
      esac
      ;;
    servidor)
      case "$CLI_ACTION" in
        deploy) deploy_servidor_vps; return $? ;;
        *) echo -e "${RED}Ação inválida para servidor: ${CLI_ACTION}${NC}"; return 1 ;;
      esac
      ;;
    pagina)
      case "$CLI_ACTION" in
        dev)
          run_pagina_dev
          rc=$?
          mark_post_run_menu
          return $rc
          ;;
        deploy) deploy_vercel_pagina; return $? ;;
        *) echo -e "${RED}Ação inválida para pagina: ${CLI_ACTION}${NC}"; return 1 ;;
      esac
      ;;
    fitflow)
      case "$CLI_ACTION" in
        run)
          run_app_module fitflow
          rc=$?
          mark_post_run_menu
          return $rc
          ;;
        deploy|deploy-only) deploy_vercel_flutter fitflow; return $? ;;
        apk) build_app_apk fitflow; return $? ;;
        aab) build_app_aab fitflow; return $? ;;
        linux) CLI_DEVICE=linux; build_app_desktop fitflow; return $? ;;
        windows) CLI_DEVICE=windows; build_app_desktop fitflow; return $? ;;
        emulate)
          fitflow_emulate_whitelabel
          rc=$?
          mark_post_run_menu
          return $rc
          ;;
        wl-apk) fitflow_build_whitelabel_apk; return $? ;;
        wl-linux) fitflow_build_whitelabel_desktop linux; return $? ;;
        wl-windows) fitflow_build_whitelabel_desktop windows; return $? ;;
        *) echo -e "${RED}Ação inválida para fitflow: ${CLI_ACTION}${NC}"; return 1 ;;
      esac
      ;;
    barber|tracker|grillflow)
      case "$CLI_ACTION" in
        run)
          run_app_module "$CLI_MODULE"
          rc=$?
          mark_post_run_menu
          return $rc
          ;;
        deploy|deploy-only) deploy_vercel_flutter "$CLI_MODULE"; return $? ;;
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
            grillflow_emulate_whitelabel
            rc=$?
            mark_post_run_menu
            return $rc
          elif [ "$CLI_MODULE" = "barber" ]; then
            barberflow_emulate_whitelabel
            rc=$?
            mark_post_run_menu
            return $rc
          else
            echo -e "${RED}emulate WL só disponível para grillflow ou barber.${NC}"; return 1
          fi
          ;;
        wl-apk)
          if [ "$CLI_MODULE" = "grillflow" ]; then
            grillflow_build_whitelabel_apk
          elif [ "$CLI_MODULE" = "barber" ]; then
            barberflow_build_whitelabel_apk
          else
            echo -e "${RED}wl-apk só disponível para grillflow ou barber.${NC}"; return 1
          fi
          return $?
          ;;
        wl-linux)
          if [ "$CLI_MODULE" = "grillflow" ]; then
            grillflow_build_whitelabel_desktop linux
          elif [ "$CLI_MODULE" = "barber" ]; then
            barberflow_build_whitelabel_desktop linux
          else
            echo -e "${RED}wl-linux só disponível para grillflow ou barber.${NC}"; return 1
          fi
          return $?
          ;;
        wl-windows)
          if [ "$CLI_MODULE" = "grillflow" ]; then
            grillflow_build_whitelabel_desktop windows
          elif [ "$CLI_MODULE" = "barber" ]; then
            barberflow_build_whitelabel_desktop windows
          else
            echo -e "${RED}wl-windows só disponível para grillflow ou barber.${NC}"; return 1
          fi
          return $?
          ;;
        wl-velopack|release-win)
          if [ "$CLI_MODULE" = "grillflow" ]; then
            grillflow_build_whitelabel_velopack
          else
            echo -e "${RED}wl-velopack/release-win só disponível para grillflow.${NC}"; return 1
          fi
          return $?
          ;;
        velopack-publish)
          if [ "$CLI_MODULE" = "grillflow" ]; then
            grillflow_velopack_publish_only
          else
            echo -e "${RED}velopack-publish só disponível para grillflow.${NC}"; return 1
          fi
          return $?
          ;;
        *) echo -e "${RED}Ação inválida: ${CLI_ACTION}${NC}"; return 1 ;;
      esac
      ;;
    admin)
      case "$CLI_ACTION" in
        run)
          run_app_module admin
          rc=$?
          mark_post_run_menu
          return $rc
          ;;
        deploy|deploy-only) deploy_vercel_flutter admin; return $? ;;
        apk) build_app_apk admin; return $? ;;
        linux) CLI_DEVICE=linux; build_app_desktop admin; return $? ;;
        windows) CLI_DEVICE=windows; build_app_desktop admin; return $? ;;
        *) echo -e "${RED}Ação inválida para admin: ${CLI_ACTION}${NC}"; return 1 ;;
      esac
      ;;
    *)
      echo -e "${RED}Módulo desconhecido: ${CLI_MODULE}${NC}"
      return 1
      ;;
  esac

  return 1
}

handle_post_run_menu() {
  if [ "$NON_INTERACTIVE" = true ]; then
    return 0
  fi
  if [ "$SHOW_POST_RUN_MENU" != true ]; then
    return 0
  fi
  if [ -z "$RESTART_CMD" ]; then
    return 0
  fi

  while true; do
    echo -e "\n${YELLOW}${BOLD}Processo finalizado.${NC}\n"
    echo -e "  ${CYAN}[1]${NC} 🔄 Reiniciar"
    echo -e "  ${CYAN}[2]${NC} 🔙 Menu principal"
    echo -e "  ${RED}[0]${NC} ❌ Sair\n"
    local end_opt
    end_opt=$(read_menu_option "👉 Opção [0-2]: ")

    case "$end_opt" in
      1)
        eval "$RESTART_CMD"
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
    echo -e "  ${YELLOW}[7]${NC} 🚀 Deploy tudo (VPS + Vercel)"
    echo -e "  ${RED}[0]${NC} ❌ Sair\n"

    local app_option
    app_option=$(read_menu_option "👉 Opção [0-7]: ")
    save_state module "$app_option"

    case "$app_option" in
      1) run_module_menu barber ;;
      2) run_module_menu tracker ;;
      3) run_module_menu grillflow ;;
      4) run_admin_menu ;;
      5) run_pagina_menu ;;
      6) run_fitflow_menu ;;
      7) deploy_all_ecosystem ;;
      0) echo -e "Saindo..."; exit 0 ;;
      *) echo -e "${RED}Opção inválida.${NC}"; sleep 1 ;;
    esac
  done
}

run_admin_menu() {
  clear
  echo -e "\n${BG_CYAN}${BOLD}           FGA_Group           ${NC}\n"
  echo -e "  ${CYAN}[1]${NC} 📱 Iniciar frontend"
  echo -e "  ${CYAN}[2]${NC} 🚀 Build + deploy Vercel"
  echo -e "  ${CYAN}[9]${NC} ⚡ Deploy rápido (sem rebuild)"
  echo -e "  ${CYAN}[3]${NC} 📦 Build APK"
  echo -e "  ${CYAN}[4]${NC} 💻 Build executável (Linux/Windows)"
  echo -e "  ${RED}[0]${NC} 🔙 Voltar\n"
  local cmd_option
  cmd_option=$(read_menu_option "👉 Opção [0-9]: ")
  case "$cmd_option" in
    1) run_app_module admin; mark_post_run_menu; break ;;
    2) deploy_vercel_flutter admin ;;
    9) CLI_ACTION=deploy-only; deploy_vercel_flutter admin ;;
    3) build_app_apk admin ;;
    4) build_app_desktop admin ;;
    0) ;;
    *) echo -e "${RED}Opção inválida.${NC}"; sleep 1 ;;
  esac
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
    echo -e "  ${CYAN}[3]${NC} 🏷️  Build APK white label → /baixar + OTA"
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
    1) run_app_module "$module"; mark_post_run_menu; break ;;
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
    1) run_pagina_dev; mark_post_run_menu; break ;;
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
  echo -e "  ${CYAN}[4]${NC} 🏷️  Build APK white label → /baixar + OTA"
  echo -e "  ${CYAN}[5]${NC} ⚡ Emular white label"
  echo -e "  ${CYAN}[6]${NC} 📦 Build AAB (Play Store)"
  echo -e "  ${CYAN}[7]${NC} 💻 Build executável (Linux/Windows)"
  echo -e "  ${CYAN}[8]${NC} 🏷️  Build executável white label (Linux/Windows)"
  echo -e "  ${RED}[0]${NC} 🔙 Voltar\n"
  local cmd_option
  cmd_option=$(read_menu_option "👉 Opção [0-9]: ")
  case "$cmd_option" in
    1) run_app_module fitflow; mark_post_run_menu; break ;;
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
