#!/bin/bash

vercel_link_project() {
  local project_dir=$1
  local vercel_folder=$2
  local project_name=$3
  local hide_git=${4:-false}

  cd "$project_dir" || return 1

  if [ -d "$vercel_folder" ]; then
    if confirm "Resetar configuração Vercel de '${project_name}'?" "n"; then
      rm -rf "$vercel_folder"
    fi
  fi

  if [ -d "$vercel_folder" ]; then
    return 0
  fi

  echo -e "${YELLOW}Configurando novo projeto Vercel: ${project_name}${NC}"
  if [ "$hide_git" = true ]; then
    mv "${ROOT_DIR}/.git" "${ROOT_DIR}/.git_temp" 2>/dev/null
  fi

  vercel link
  local status=$?

  if [ "$hide_git" = true ]; then
    restore_git
  fi

  if [ $status -ne 0 ] || [ ! -f "${project_dir}/.vercel/project.json" ]; then
    echo -e "${RED}Link com a Vercel falhou ou foi cancelado.${NC}"
    return 1
  fi
  return 0
}

write_fitflow_prebuilt_config() {
  cat > "${ROOT_DIR}/.vercel/output/config.json" <<'EOF'
{
  "version": 3,
  "routes": [
    {
      "src": "/api/(.*)",
      "dest": "http://167.172.136.42:4000/api/$1"
    },
    {
      "src": "/auth/(.*)",
      "dest": "http://167.172.136.42:4000/auth/$1"
    },
    {
      "src": "/uploads/(.*)",
      "dest": "http://167.172.136.42:4000/uploads/$1"
    },
    {
      "handle": "filesystem"
    },
    {
      "src": "/(.*)",
      "dest": "/index.html"
    }
  ]
}
EOF
}

patch_fitflow_pwa_index() {
  local index="${ROOT_DIR}/frontend/build/web/index.html"
  if [ ! -f "$index" ]; then
    return 0
  fi

  sed -i \
    -e 's|href="icons/Icon-192.png"|href="/api/fitflow/apple-touch-icon"|g' \
    -e 's|href="icons/Icon-512.png"|href="/api/fitflow/apple-touch-icon"|g' \
    "$index"

  if ! grep -q '/api/fitflow/apple-touch-icon' "$index"; then
    echo -e "${YELLOW}Aviso: apple-touch-icon do CT não aplicado em build/web/index.html${NC}"
  fi
}

package_fitflow_prebuilt() {
  local build_dir="${ROOT_DIR}/frontend/build/web"

  if [ ! -f "${build_dir}/main.dart.js" ]; then
    echo -e "${RED}Build web não encontrado em frontend/build/web.${NC}"
    echo -e "${YELLOW}Rode primeiro: ./run.sh fitflow deploy -y${NC}"
    return 1
  fi

  if [ ! -f "${build_dir}/index.html" ] || [ ! -f "${build_dir}/flutter_bootstrap.js" ]; then
    echo -e "${RED}Build web incompleto (falta index.html ou flutter_bootstrap.js).${NC}"
    echo -e "${YELLOW}Rode um build completo: ./run.sh fitflow deploy -y${NC}"
    return 1
  fi

  cp "${ROOT_DIR}/frontend/vercel.json" "${build_dir}/"

  patch_fitflow_pwa_index

  cd "${ROOT_DIR}" || return 1
  mkdir -p .vercel/output/static
  rm -rf .vercel/output/static/*
  rsync -a "${build_dir}/" .vercel/output/static/ --exclude='.vercel'
  write_fitflow_prebuilt_config
  printf '{"projectId":"%s","orgId":"%s"}\n' \
    "$FITFLOW_VERCEL_PROJECT_ID" "$FITFLOW_VERCEL_ORG_ID" > .vercel/project.json
  return 0
}

deploy_fitflow_prebuilt() {
  local deploy_start
  deploy_start=$(date +%s)

  package_fitflow_prebuilt || return 1

  echo -e "${CYAN}Enviando pacote prebuilt para Vercel...${NC}"
  vercel deploy --prebuilt --prod --yes
  local deploy_status=$?

  local deploy_elapsed=$(( $(date +%s) - deploy_start ))
  restore_git
  cd "${ROOT_DIR}" || true

  if [ $deploy_status -ne 0 ]; then
    echo -e "${RED}Falha no deploy Vercel (FitFlow prebuilt).${NC}"
    return 1
  fi

  echo -e "${GREEN}Deploy Vercel concluído em ${deploy_elapsed}s.${NC}"
  echo -e "${CYAN}Produção: https://fitflow-mu-ten.vercel.app${NC}"
  return 0
}

build_flutter_web_release() {
  local module=$1
  local target_file=${APP_ENTRYPOINT[$module]}
  local project_name=${APP_VERCEL_PROJECT[$module]}
  local build_start
  build_start=$(date +%s)

  check_prereqs flutter || return 1

  echo -e "${GREEN}Compilando Flutter Web: ${project_name}${NC}"
  cd "${ROOT_DIR}/frontend" || return 1

  node scripts/filter_assets.js "$project_name" 2>/dev/null || true

  local app_title=${APP_WEB_TITLE[$module]:-FGA OS}
  local app_icon=${APP_WEB_ICON[$module]:-}

  sed -i "s/<title>Sentinela GPS<\/title>/<title>${app_title}<\/title>/g" web/index.html
  sed -i "s/content=\"Sentinela GPS\"/content=\"${app_title}\"/g" web/index.html
  sed -i "s/<title>FitFlow<\/title>/<title>${app_title}<\/title>/g" web/index.html
  if [ -f "web/manifest.json" ]; then
    sed -i "s/\"name\": \"Sentinela GPS\"/\"name\": \"${app_title}\"/g" web/manifest.json
    sed -i "s/\"short_name\": \"Sentinela GPS\"/\"short_name\": \"${app_title}\"/g" web/manifest.json
    sed -i "s/\"name\": \"FitFlow\"/\"name\": \"${app_title}\"/g" web/manifest.json
    sed -i "s/\"short_name\": \"FitFlow\"/\"short_name\": \"${app_title}\"/g" web/manifest.json
  fi
  if [ -n "$app_icon" ] && [ -f "$app_icon" ]; then
    cp "$app_icon" web/favicon.png
    mkdir -p web/icons
    cp "$app_icon" web/icons/Icon-192.png
    cp "$app_icon" web/icons/Icon-512.png
    cp "$app_icon" web/icons/Icon-maskable-192.png
    cp "$app_icon" web/icons/Icon-maskable-512.png
  fi

  # shellcheck disable=SC2086
  flutter build web -t "$target_file" --release $FLUTTER_WEB_BUILD_FLAGS
  local build_status=$?

  git checkout -- web/index.html web/manifest.json web/favicon.png web/icons/ 2>/dev/null || true
  node scripts/filter_assets.js restore 2>/dev/null || true

  local build_elapsed=$(( $(date +%s) - build_start ))
  if [ $build_status -ne 0 ]; then
    echo -e "${RED}Falha no build Flutter Web após ${build_elapsed}s.${NC}"
    cd "${ROOT_DIR}" || true
    return 1
  fi

  if [ "$module" = "fitflow" ]; then
    patch_fitflow_pwa_index
  fi

  local build_size
  build_size=$(du -sh build/web 2>/dev/null | awk '{print $1}')
  echo -e "${GREEN}Build concluído em ${build_elapsed}s (${build_size:-?}).${NC}"
  cd "${ROOT_DIR}" || true
  return 0
}

write_vercel_project_json() {
  local dest_dir=$1
  local project_id=$2
  local org_id=${3:-$VERCEL_ORG_ID}
  mkdir -p "${dest_dir}/.vercel"
  printf '{"projectId":"%s","orgId":"%s"}\n' "$project_id" "$org_id" > "${dest_dir}/.vercel/project.json"
}

deploy_flutter_static_to_vercel() {
  local module=$1
  local deploy_start
  deploy_start=$(date +%s)
  local build_dir="${ROOT_DIR}/frontend/build/web"
  local project_name=${APP_VERCEL_PROJECT[$module]}
  local project_id=${APP_VERCEL_PROJECT_ID[$module]}
  local project_url=${APP_VERCEL_URL[$module]:-}

  if [ -z "$project_id" ]; then
    echo -e "${RED}Project ID Vercel não configurado para: ${module}${NC}"
    return 1
  fi

  if [ ! -f "${build_dir}/main.dart.js" ] || [ ! -f "${build_dir}/index.html" ]; then
    echo -e "${RED}Build web não encontrado em frontend/build/web.${NC}"
    echo -e "${YELLOW}Rode primeiro: ./run.sh ${module} deploy -y${NC}"
    return 1
  fi

  cp "${ROOT_DIR}/frontend/vercel.json" "${build_dir}/"
  write_vercel_project_json "$build_dir" "$project_id"

  cd "$build_dir" || return 1
  echo -e "${CYAN}Enviando ${project_name} para Vercel...${NC}"
  vercel --prod --yes
  local deploy_status=$?

  restore_git
  cd "${ROOT_DIR}" || true

  local deploy_elapsed=$(( $(date +%s) - deploy_start ))
  if [ $deploy_status -ne 0 ]; then
    echo -e "${RED}Falha no deploy Vercel (${project_name}).${NC}"
    return 1
  fi

  echo -e "${GREEN}Deploy Vercel (${project_name}) concluído em ${deploy_elapsed}s.${NC}"
  if [ -n "$project_url" ]; then
    echo -e "${CYAN}Produção: ${project_url}${NC}"
  fi
  return 0
}

deploy_vercel_flutter() {
  local module=$1
  local deploy_only=false
  local project_name=${APP_VERCEL_PROJECT[$module]}
  local skip_pause=${2:-false}
  local total_start
  total_start=$(date +%s)

  if [ "$CLI_ACTION" = "deploy-only" ]; then
    deploy_only=true
  fi

  check_prereqs vercel || return 1

  if [ "$deploy_only" = true ]; then
    echo -e "${GREEN}Deploy rápido Vercel (sem rebuild): ${project_name}${NC}"
  else
    echo -e "${GREEN}Build web + deploy Vercel: ${project_name}${NC}"
    build_flutter_web_release "$module" || return 1
  fi

  if [ "$module" = "fitflow" ]; then
    deploy_fitflow_prebuilt || return 1
  else
    deploy_flutter_static_to_vercel "$module" || return 1
  fi

  local total_elapsed=$(( $(date +%s) - total_start ))
  echo -e "${CYAN}Tempo total (${project_name}): ${total_elapsed}s${NC}"
  if [ "$skip_pause" != true ]; then
    pause_menu
  fi
  return 0
}

deploy_vercel_pagina() {
  local skip_pause=${1:-false}
  check_prereqs node || return 1
  check_prereqs vercel || return 1

  echo -e "${GREEN}Deploy da página Next.js para Vercel...${NC}"
  cd "${ROOT_DIR}/pagina" || return 1

  write_vercel_project_json "$(pwd)" "$PAGINA_VERCEL_PROJECT_ID"
  vercel --prod --yes
  local deploy_status=$?
  cd "${ROOT_DIR}" || true

  if [ $deploy_status -ne 0 ]; then
    echo -e "${RED}Falha no deploy Vercel (pagina).${NC}"
    return 1
  fi

  echo -e "${GREEN}Deploy concluído.${NC}"
  echo -e "${CYAN}Produção: ${PAGINA_VERCEL_URL}${NC}"
  if [ "$skip_pause" != true ]; then
    pause_menu
  fi
  return 0
}

deploy_all_ecosystem() {
  local total_start
  total_start=$(date +%s)
  local ok_list=()
  local fail_list=()
  local module
  local step=0
  local total_steps=$(( ${#DEPLOY_ALL_FLUTTER_MODULES[@]} + 2 ))

  clear
  echo -e "\n${BG_CYAN}${BOLD}   🚀 Deploy completo (VPS + Vercel)   ${NC}\n"
  echo -e "  ${CYAN}1.${NC} Backend → VPS"
  for module in "${DEPLOY_ALL_FLUTTER_MODULES[@]}"; do
    echo -e "  ${CYAN}•${NC} ${APP_NAME[$module]} → Vercel (${APP_VERCEL_PROJECT[$module]})"
  done
  echo -e "  ${CYAN}•${NC} Sites FitFlow (Next.js) → Vercel"
  echo ""

  if [ "$NON_INTERACTIVE" != true ]; then
    if ! confirm "Confirmar build + deploy de TODOS os projetos?" "n"; then
      echo -e "${YELLOW}Cancelado.${NC}"
      return 1
    fi
  fi

  local prev_ni=$NON_INTERACTIVE
  local prev_action=$CLI_ACTION
  NON_INTERACTIVE=true
  CLI_ACTION=deploy

  step=$((step + 1))
  echo -e "\n${BOLD}═══ [${step}/${total_steps}] Backend VPS ═══${NC}"
  if deploy_servidor_vps; then
    ok_list+=("VPS (servidor)")
  else
    fail_list+=("VPS (servidor)")
  fi

  for module in "${DEPLOY_ALL_FLUTTER_MODULES[@]}"; do
    step=$((step + 1))
    echo -e "\n${BOLD}═══ [${step}/${total_steps}] ${APP_NAME[$module]} (Vercel) ═══${NC}"
    CLI_ACTION=deploy
    if deploy_vercel_flutter "$module" true; then
      ok_list+=("${APP_NAME[$module]}")
    else
      fail_list+=("${APP_NAME[$module]}")
    fi
  done

  step=$((step + 1))
  echo -e "\n${BOLD}═══ [${step}/${total_steps}] Sites FitFlow / pagina (Vercel) ═══${NC}"
  if deploy_vercel_pagina true; then
    ok_list+=("Sites FitFlow (pagina)")
  else
    fail_list+=("Sites FitFlow (pagina)")
  fi

  NON_INTERACTIVE=$prev_ni
  CLI_ACTION=$prev_action
  cd "${ROOT_DIR}" || true

  local total_elapsed=$(( $(date +%s) - total_start ))
  echo -e "\n${BOLD}════════ Resumo do deploy completo ════════${NC}"
  echo -e "${GREEN}OK (${#ok_list[@]}):${NC} ${ok_list[*]:-nenhum}"
  if [ ${#fail_list[@]} -gt 0 ]; then
    echo -e "${RED}Falhas (${#fail_list[@]}):${NC} ${fail_list[*]}"
  fi
  echo -e "${CYAN}Tempo total: ${total_elapsed}s${NC}\n"

  pause_menu
  [ ${#fail_list[@]} -eq 0 ]
}

run_pagina_dev() {
  check_prereqs node || return 1
  echo -e "${GREEN}Iniciando Next.js (dev)...${NC}"
  RESTART_CMD="cd \"$ROOT_DIR/pagina\" && npm run dev"
  cd "${ROOT_DIR}/pagina" && npm run dev
}

run_tracker_simulator() {
  check_prereqs node || return 1
  echo -e "${GREEN}Iniciando simulador J16...${NC}"
  RESTART_CMD="cd \"$ROOT_DIR/servidor\" && node simulador_j16.js"
  cd "${ROOT_DIR}/servidor" && node simulador_j16.js
}
