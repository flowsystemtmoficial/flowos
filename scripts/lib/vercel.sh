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

deploy_vercel_flutter() {
  local module=$1
  local target_file=${APP_ENTRYPOINT[$module]}
  local project_name=${APP_VERCEL_PROJECT[$module]}
  local vercel_folder_name=${APP_VERCEL_FOLDER[$module]}
  local vercel_folder="${ROOT_DIR}/${vercel_folder_name}"

  check_prereqs flutter || return 1
  check_prereqs vercel || return 1

  echo -e "${GREEN}Build web + deploy Vercel: ${project_name}${NC}"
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

  flutter build web -t "$target_file" --release
  local build_status=$?

  git checkout -- web/index.html web/manifest.json web/favicon.png web/icons/ 2>/dev/null || true
  node scripts/filter_assets.js restore 2>/dev/null || true

  if [ $build_status -ne 0 ]; then
    echo -e "${RED}Falha no build Flutter Web.${NC}"
    cd "${ROOT_DIR}" || true
    return 1
  fi

  cp vercel.json build/web/
  mkdir -p build/web/.vercel

  if [ -d "$vercel_folder" ]; then
    cp -a "${vercel_folder}/." build/web/.vercel/
  else
    cd build/web || return 1
    vercel_link_project "$(pwd)" ".vercel" "$project_name" true || {
      cd "${ROOT_DIR}"
      return 1
    }
    cd "${ROOT_DIR}/frontend" || return 1
  fi

  cd build/web || return 1
  vercel --prod -d
  restore_git

  cd "${ROOT_DIR}/frontend" || return 1
  mkdir -p "$vercel_folder"
  cp -a build/web/.vercel/. "$vercel_folder/" 2>/dev/null || true

  cd "${ROOT_DIR}" || true
  echo -e "${GREEN}Deploy Vercel concluído.${NC}"
  pause_menu
}

deploy_vercel_pagina() {
  check_prereqs node || return 1
  check_prereqs vercel || return 1

  echo -e "${GREEN}Deploy da página Next.js para Vercel...${NC}"
  cd "${ROOT_DIR}/pagina" || return 1

  vercel_link_project "$(pwd)" ".vercel" "pagina-fitflow" false || {
    cd "${ROOT_DIR}"
    return 1
  }

  vercel --prod
  cd "${ROOT_DIR}" || true
  echo -e "${GREEN}Deploy concluído.${NC}"
  pause_menu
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
