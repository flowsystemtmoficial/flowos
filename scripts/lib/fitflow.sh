#!/bin/bash

validate_wl_slug() {
  local slug=$1
  local api_url=${FLOWOS_API_URL:-$VPS_API_URL}
  local status
  status=$(curl -k -s -o /dev/null -w "%{http_code}" "${api_url}/api/fitflow/whitelabel/config?slug=${slug}" 2>/dev/null)
  if [ "$status" = "200" ]; then
    return 0
  fi
  echo -e "${RED}Slug '${slug}' não encontrado em ${api_url}.${NC}"
  return 1
}

fetch_organizations() {
  local err_file
  err_file=$(mktemp)
  local org_list
  org_list=$(FLOWOS_API_URL="${FLOWOS_API_URL:-$VPS_API_URL}" node "${ROOT_DIR}/servidor/scripts/get_orgs.js" 2>"$err_file")
  local exit_status=$?

  if [ $exit_status -ne 0 ] || [ -z "$org_list" ]; then
    if [ -s "$err_file" ]; then
      echo -e "${YELLOW}$(cat "$err_file")${NC}"
    fi
    rm -f "$err_file"
    return 1
  fi

  rm -f "$err_file"
  echo "$org_list"
}

select_organization() {
  local slugs=()
  local names=()
  local count=0
  local filter=""

  echo -e "${CYAN}Carregando organizações (banco local ou VPS)...${NC}"

  local org_list
  org_list=$(fetch_organizations) || org_list=""

  load_orgs_into_arrays() {
    slugs=()
    names=()
    count=0
    local line slug name
    while IFS='|' read -r slug name; do
      [ -z "$slug" ] && continue
      if [ -n "$filter" ]; then
        if ! echo "${slug} ${name}" | grep -qi "$filter"; then
          continue
        fi
      fi
      slugs+=("$slug")
      names+=("$name")
      count=$((count + 1))
    done <<< "$org_list"
  }

  load_orgs_into_arrays

  local last_slug
  last_slug=$(load_state wl_slug)

  while true; do
    if [ $count -gt 0 ]; then
      echo -e "\n${BG_CYAN}${BOLD}     Selecione a Organização (CT) FitFlow:     ${NC}\n"
      local i
      for ((i=0; i<count; i++)); do
        echo -e "  ${CYAN}[$((i+1))]${NC} ${slugs[i]} (${names[i]})"
      done
      [ -n "$filter" ] && echo -e "  ${YELLOW}Filtro ativo: ${filter}${NC}"
      [ -n "$last_slug" ] && echo -e "  ${CYAN}[L]${NC} Último slug: ${last_slug}"
      echo -e "  ${CYAN}[F]${NC} Filtrar lista"
      echo -e "  ${CYAN}[M]${NC} Digitar slug manualmente"
      echo -e "  ${RED}[0]${NC} Cancelar\n"
      local org_opt
      org_opt=$(read_menu_option "👉 Opção [1-$count, F, M, L, 0]: ")

      if [[ "$org_opt" =~ ^[0-9]+$ ]] && [ "$org_opt" -ge 1 ] && [ "$org_opt" -le "$count" ]; then
        WL_SLUG="${slugs[$((org_opt-1))]}"
        save_state wl_slug "$WL_SLUG"
        return 0
      elif [[ "$org_opt" =~ ^[fF]$ ]]; then
        read -p "👉 Filtrar por: " filter
        load_orgs_into_arrays
        continue
      elif [[ "$org_opt" =~ ^[mM]$ ]]; then
        read -p "👉 Digite o slug (ex: ctjhowntopteam): " WL_SLUG
        if [ -n "$WL_SLUG" ] && validate_wl_slug "$WL_SLUG"; then
          save_state wl_slug "$WL_SLUG"
          return 0
        fi
        echo -e "${RED}Slug inválido.${NC}"
        return 1
      elif [[ "$org_opt" =~ ^[lL]$ ]] && [ -n "$last_slug" ]; then
        WL_SLUG="$last_slug"
        if validate_wl_slug "$WL_SLUG"; then
          return 0
        fi
        return 1
      elif [ "$org_opt" = "0" ]; then
        WL_SLUG=""
        return 1
      else
        echo -e "${RED}Opção inválida.${NC}"
      fi
    else
      echo -e "${YELLOW}Não foi possível carregar a lista (banco local nem VPS).${NC}"
      read -p "👉 Digite o slug (ex: ctjhowntopteam): " WL_SLUG
      if [ -n "$WL_SLUG" ] && validate_wl_slug "$WL_SLUG"; then
        save_state wl_slug "$WL_SLUG"
        return 0
      fi
      echo -e "${RED}Slug inválido.${NC}"
      return 1
    fi
  done
}

resolve_organization_slug() {
  if [ -n "$CLI_SLUG" ]; then
    WL_SLUG="$CLI_SLUG"
    if validate_wl_slug "$WL_SLUG"; then
      save_state wl_slug "$WL_SLUG"
      return 0
    fi
    return 1
  fi
  select_organization
}

choose_fitflow_device() {
  if [ -n "$CLI_DEVICE" ]; then
    case "$CLI_DEVICE" in
      web|chrome) FITFLOW_DEVICE=web; return 0 ;;
      mobile|usb|android) FITFLOW_DEVICE=mobile; return 0 ;;
    esac
  fi

  echo -e "\n${BG_CYAN}${BOLD}   Onde deseja emular?   ${NC}\n"
  echo -e "  ${CYAN}[1]${NC} 🌐 Navegador (Chrome)"
  echo -e "  ${CYAN}[2]${NC} 📱 Celular (USB)\n"
  local device_opt
  device_opt=$(read_menu_option "👉 Escolha [1-2]: ")
  case "$device_opt" in
    1) FITFLOW_DEVICE=web ;;
    2) FITFLOW_DEVICE=mobile ;;
    *) echo -e "${RED}Opção inválida.${NC}"; return 1 ;;
  esac
  save_state device "$FITFLOW_DEVICE"
}

choose_fitflow_backend() {
  if [ -n "$CLI_BACKEND" ]; then
    case "$CLI_BACKEND" in
      local|localhost) FITFLOW_BACKEND=local ;;
      vps|remote) FITFLOW_BACKEND=vps ;;
      *) echo -e "${RED}Backend inválido: ${CLI_BACKEND}${NC}"; return 1 ;;
    esac
  else
    echo -e "\n${BG_CYAN}${BOLD}   Qual backend deseja utilizar?   ${NC}\n"
    echo -e "  ${CYAN}[1]${NC} 💻 Localhost"
    echo -e "  ${CYAN}[2]${NC} 🌐 VPS Remota (${VPS_API_URL})\n"
    local server_opt
    server_opt=$(read_menu_option "👉 Escolha [1-2]: ")
    case "$server_opt" in
      1) FITFLOW_BACKEND=local ;;
      2) FITFLOW_BACKEND=vps ;;
      *) echo -e "${RED}Opção inválida.${NC}"; return 1 ;;
    esac
  fi
  save_state backend "$FITFLOW_BACKEND"
}

configure_fitflow_backend() {
  choose_fitflow_backend || return 1

  if [ "$FITFLOW_BACKEND" = "local" ]; then
    offer_start_local_server || return 1
    if [ "$FITFLOW_DEVICE" = "mobile" ]; then
      check_prereqs adb || true
      echo -e "${YELLOW}Configurando adb reverse (porta 4000)...${NC}"
      adb reverse tcp:4000 tcp:4000 2>/dev/null || echo -e "${RED}adb reverse falhou. Conecte o celular via USB.${NC}"
    fi
    export FLOWOS_API_URL="$LOCAL_API_URL"
    export FLOWOS_SERVER_URL="$LOCAL_API_URL"
  else
    export FLOWOS_API_URL="$VPS_API_URL_LEGACY"
    unset FLOWOS_SERVER_URL
  fi
}

configure_fitflow_whitelabel_backend() {
  choose_fitflow_backend || return 1
  if [ "$FITFLOW_BACKEND" = "local" ]; then
    offer_start_local_server || return 1
    export FLOWOS_API_URL="$LOCAL_API_URL"
    export FLOWOS_SERVER_URL="$LOCAL_API_URL"
  else
    export FLOWOS_API_URL="$VPS_API_URL_LEGACY"
    unset FLOWOS_SERVER_URL
  fi
}

fitflow_build_whitelabel_apk() {
  resolve_organization_slug || return 1
  configure_fitflow_whitelabel_backend || return 1

  echo -e "${GREEN}Gerando APK white label para '${WL_SLUG}'...${NC}"
  cd "${ROOT_DIR}/frontend" || return 1
  ./build_client.sh "$WL_SLUG" apk
  local build_status=$?
  cd "${ROOT_DIR}" || true

  if [ $build_status -eq 0 ]; then
    mkdir -p "$HOME/Desktop"
    local apk_path=""
    if [ -f "${ROOT_DIR}/frontend/build/app/outputs/flutter-apk/app-fitflow-arm64-v8a-release.apk" ]; then
      apk_path="${ROOT_DIR}/frontend/build/app/outputs/flutter-apk/app-fitflow-arm64-v8a-release.apk"
    elif [ -f "${ROOT_DIR}/frontend/build/app/outputs/flutter-apk/app-fitflow-release.apk" ]; then
      apk_path="${ROOT_DIR}/frontend/build/app/outputs/flutter-apk/app-fitflow-release.apk"
    fi
    if [ -n "$apk_path" ]; then
      cp "$apk_path" "$HOME/Desktop/${WL_SLUG}.apk"
      echo -e "${GREEN}APK copiado: $HOME/Desktop/${WL_SLUG}.apk${NC}"
    fi

    local wl_app_name wl_version wl_build
    wl_app_name=$(read_whitelabel_app_name "$WL_SLUG")
    wl_version=$(node -e "try{console.log(JSON.parse(require('fs').readFileSync('${ROOT_DIR}/frontend/clients/${WL_SLUG}/config.json','utf8')).version_name||'')}catch(e){console.log('')}")
    wl_build=$(node -e "try{console.log(JSON.parse(require('fs').readFileSync('${ROOT_DIR}/frontend/clients/${WL_SLUG}/config.json','utf8')).version_code||'')}catch(e){console.log('')}")
    local featured="false"
    [ "$WL_SLUG" = "ctjhowntopteam" ] && featured="true"
    publish_apk_outputs "${ROOT_DIR}/frontend/build/app/outputs/flutter-apk" "$WL_SLUG" "$wl_app_name" "fitflow" "$wl_version" "$wl_build" "$featured"
  fi
  pause_menu
}

fitflow_build_whitelabel_desktop() {
  local platform=$1
  if [ -z "$platform" ]; then
    platform=$(choose_desktop_platform) || return 1
  fi
  validate_desktop_platform "$platform" || return 1
  resolve_organization_slug || return 1
  configure_fitflow_whitelabel_backend || return 1

  echo -e "${GREEN}Gerando executável ${platform} white label FitFlow para '${WL_SLUG}'...${NC}"
  cd "${ROOT_DIR}/frontend" || return 1
  ./build_client.sh "$WL_SLUG" "$platform"
  local build_status=$?
  cd "${ROOT_DIR}" || true

  if [ $build_status -eq 0 ]; then
    local wl_app_name
    wl_app_name=$(read_whitelabel_app_name "$WL_SLUG")
    move_whitelabel_desktop_bundle "$platform" "$WL_SLUG" "$wl_app_name"
  fi
  pause_menu
}

fitflow_emulate_whitelabel() {
  resolve_organization_slug || return 1
  choose_fitflow_device || return 1
  configure_fitflow_backend || return 1

  cd "${ROOT_DIR}/frontend" || return 1
  local mode="run"
  [ "$FITFLOW_DEVICE" = "web" ] && mode="run-web"

  echo -e "${GREEN}Emulando white label (${FITFLOW_DEVICE}) para '${WL_SLUG}'...${NC}"
  RESTART_CMD="cd \"$ROOT_DIR/frontend\" && FLOWOS_API_URL=\"$FLOWOS_API_URL\" FLOWOS_SERVER_URL=\"${FLOWOS_SERVER_URL:-}\" ./build_client.sh \"$WL_SLUG\" $mode"
  ./build_client.sh "$WL_SLUG" "$mode"
  cd "${ROOT_DIR}" || true
  pause_menu
}
