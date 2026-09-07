#!/bin/bash

get_flavor_arg() {
  local target_file=$1
  local flavor=""
  if [[ "$target_file" == *"grillflow"* ]]; then flavor="grillflow"; fi
  if [[ "$target_file" == *"barber"* ]]; then flavor="barberflow"; fi
  if [[ "$target_file" == *"tracker"* ]]; then flavor="tracker"; fi
  if [[ "$target_file" == *"admin"* ]]; then flavor="admin"; fi
  if [[ "$target_file" == *"fitflow"* ]]; then flavor="fitflow"; fi
  echo "$flavor"
}

run_flutter_app() {
  local target_file=$1
  local flavor
  flavor=$(get_flavor_arg "$target_file")
  local flavor_arg=""
  [ -n "$flavor" ] && flavor_arg="--flavor $flavor"

  check_prereqs flutter || return 1
  cd "${ROOT_DIR}/frontend" || return 1

  local device_opt=${CLI_DEVICE:-}
  if [ -z "$device_opt" ]; then
    echo -e "\n${BG_CYAN}${BOLD}     Onde deseja rodar?     ${NC}\n"
    echo -e "  ${CYAN}[1]${NC} 📱 Mobile"
    echo -e "  ${CYAN}[2]${NC} 🌐 Web"
    echo -e "  ${CYAN}[3]${NC} 💻 Desktop"
    echo -e "  ${RED}[0]${NC} ❌ Cancelar\n"
    device_opt=$(read_menu_option "👉 Opção [0-3]: ")
  else
    case "$device_opt" in
      web|chrome) device_opt=2 ;;
      mobile|usb|android) device_opt=1 ;;
      desktop|linux) device_opt=3 ;;
    esac
  fi

  case $device_opt in
    1)
      echo -e "${GREEN}Iniciando no mobile...${NC}"
      check_prereqs adb || true
      local android_dev
      android_dev=$(flutter devices | grep -m 1 "android-arm" | awk -F'•' '{print $2}' | xargs)
      if [ -n "$android_dev" ]; then
        RESTART_CMD="cd \"$ROOT_DIR/frontend\" && flutter run $flavor_arg -d \"$android_dev\" -t \"$target_file\""
        flutter run $flavor_arg -d "$android_dev" -t "$target_file"
      else
        echo -e "${YELLOW}Nenhum Android encontrado. Usando Chrome...${NC}"
        RESTART_CMD="cd \"$ROOT_DIR/frontend\" && flutter run -d chrome -t \"$target_file\""
        flutter run -d chrome -t "$target_file"
      fi
      ;;
    2)
      echo -e "${GREEN}Iniciando na web...${NC}"
      RESTART_CMD="cd \"$ROOT_DIR/frontend\" && flutter run -d chrome -t \"$target_file\""
      flutter run -d chrome -t "$target_file"
      ;;
    3)
      echo -e "${GREEN}Iniciando no desktop...${NC}"
      RESTART_CMD="cd \"$ROOT_DIR/frontend\" && flutter run -d linux -t \"$target_file\""
      flutter run -d linux -t "$target_file"
      ;;
    0)
      echo -e "Execução cancelada."
      RESTART_CMD=""
      ;;
    *)
      echo -e "${RED}Opção inválida.${NC}"
      RESTART_CMD=""
      ;;
  esac
  cd "${ROOT_DIR}" || true
}

clean_flutter_project() {
  echo -e "${YELLOW}Limpando cache do Flutter (flutter clean)...${NC}"
  flutter clean || return 1
  echo -e "${YELLOW}Restaurando dependências (flutter pub get)...${NC}"
  flutter pub get || return 1
}

move_apk_to_desktop() {
  local app_name=$1
  local flavor=$2
  local dest_dir="$HOME/Desktop"
  local output_dir="${ROOT_DIR}/frontend/build/app/outputs/flutter-apk"

  mkdir -p "$dest_dir"

  local candidates=()
  if [ -n "$flavor" ]; then
    candidates+=("$output_dir/app-${flavor}-arm64-v8a-release.apk")
    candidates+=("$output_dir/app-${flavor}-release.apk")
    candidates+=("$output_dir/app-${flavor}-debug.apk")
  fi
  candidates+=("$output_dir/app-arm64-v8a-release.apk")
  candidates+=("$output_dir/app-release.apk")
  candidates+=("$output_dir/app-debug.apk")

  local apk=""
  local candidate
  for candidate in "${candidates[@]}"; do
    if [ -f "$candidate" ]; then
      apk="$candidate"
      break
    fi
  done

  if [ -z "$apk" ] && [ -n "$flavor" ]; then
    apk=$(find "$output_dir" -maxdepth 1 -name "app-${flavor}-*-release.apk" | head -n 1)
  fi
  if [ -z "$apk" ]; then
    apk=$(find "$output_dir" -maxdepth 1 -name "*.apk" | head -n 1)
  fi

  if [ -n "$apk" ]; then
    cp "$apk" "$dest_dir/${app_name}.apk"
    echo -e "${GREEN}APK copiado: ${dest_dir}/${app_name}.apk${NC}"
    find "$output_dir" -maxdepth 1 -name "app-${flavor}-*-release.apk" 2>/dev/null | while read -r split_apk; do
      [ "$split_apk" = "$apk" ] && continue
      local abi
      abi=$(basename "$split_apk" | sed -E "s/app-${flavor}-(.*)-release.apk/\1/")
      cp "$split_apk" "$dest_dir/${app_name}-${abi}.apk" 2>/dev/null || true
    done
  else
    echo -e "${RED}Erro: APK não encontrado em ${output_dir}.${NC}"
    return 1
  fi
}

build_flutter_apk() {
  local flavor=$1
  local target_file=$2
  local app_name=$3
  local module_id=${4:-$app_name}

  check_prereqs flutter || return 1
  echo -e "${GREEN}Gerando APK do ${app_name}...${NC}"
  cd "${ROOT_DIR}/frontend" || return 1

  clean_flutter_project || return 1

  [ -n "$flavor" ] && ASSET_FILTER_OWNER_PID="$$" node scripts/filter_assets.js "$flavor" 2>/dev/null || true

  local build_number
  build_number=$(git -C "${ROOT_DIR}" rev-list --count HEAD 2>/dev/null || echo "3")
  local build_status=0

  while true; do
    build_status=0
    if [ -n "$flavor" ]; then
      flutter build apk --split-per-abi --flavor "$flavor" -t "$target_file" --build-number="$build_number" || build_status=$?
    else
      flutter build apk --split-per-abi -t "$target_file" --build-number="$build_number" || build_status=$?
    fi

    if [ $build_status -eq 0 ]; then
      break
    fi

    echo -e "${RED}Erro: falha na compilação do APK.${NC}"
    if offer_retry_build; then
      echo -e "${YELLOW}Reiniciando build do APK...${NC}"
      continue
    fi

    node scripts/filter_assets.js restore 2>/dev/null || true
    cd "${ROOT_DIR}" || true
    return 1
  done

  node scripts/filter_assets.js restore 2>/dev/null || true
  cd "${ROOT_DIR}" || true

  move_apk_to_desktop "$app_name" "$flavor"
  publish_apk_outputs "${ROOT_DIR}/frontend/build/app/outputs/flutter-apk" "$module_id" "$app_name" "$flavor" "" "$build_number" "false"
  pause_menu
}

build_flutter_aab() {
  local flavor=$1
  local target_file=$2
  local app_name=$3

  check_prereqs flutter || return 1
  echo -e "${GREEN}Gerando AAB do ${app_name}...${NC}"
  cd "${ROOT_DIR}/frontend" || return 1

  clean_flutter_project || return 1

  [ -n "$flavor" ] && ASSET_FILTER_OWNER_PID="$$" node scripts/filter_assets.js "$flavor" 2>/dev/null || true

  local build_number
  build_number=$(git -C "${ROOT_DIR}" rev-list --count HEAD 2>/dev/null || echo "3")
  local build_status=0

  while true; do
    build_status=0
    if [ -n "$flavor" ]; then
      flutter build appbundle --flavor "$flavor" -t "$target_file" --build-number="$build_number" || build_status=$?
    else
      flutter build appbundle -t "$target_file" --build-number="$build_number" || build_status=$?
    fi

    if [ $build_status -eq 0 ]; then
      break
    fi

    echo -e "${RED}Erro: falha na compilação do AAB.${NC}"
    if offer_retry_build; then
      echo -e "${YELLOW}Reiniciando build do AAB...${NC}"
      continue
    fi

    node scripts/filter_assets.js restore 2>/dev/null || true
    cd "${ROOT_DIR}" || true
    return 1
  done

  node scripts/filter_assets.js restore 2>/dev/null || true
  cd "${ROOT_DIR}" || true

  local output_dir="${ROOT_DIR}/frontend/build/app/outputs/bundle/${flavor}Release"
  local dest_dir="$HOME/Desktop"
  mkdir -p "$dest_dir"

  if [ -f "$output_dir/app-${flavor}-release.aab" ]; then
    cp "$output_dir/app-${flavor}-release.aab" "$dest_dir/${app_name}.aab"
    echo -e "${GREEN}AAB copiado: ${dest_dir}/${app_name}.aab${NC}"
  else
    local found_aab
    found_aab=$(find "${ROOT_DIR}/frontend/build/app/outputs/bundle" -name "*.aab" | head -n 1)
    if [ -n "$found_aab" ]; then
      cp "$found_aab" "$dest_dir/${app_name}.aab"
      echo -e "${GREEN}AAB copiado: ${dest_dir}/${app_name}.aab${NC}"
    else
      echo -e "${RED}Erro: AAB não encontrado.${NC}"
    fi
  fi
  pause_menu
}

run_app_module() {
  local module=$1
  run_flutter_app "${APP_ENTRYPOINT[$module]}"
}

build_app_apk() {
  local module=$1
  build_flutter_apk "${APP_FLAVOR[$module]}" "${APP_ENTRYPOINT[$module]}" "${APP_NAME[$module]}" "$module"
}

build_app_aab() {
  local module=$1
  build_flutter_aab "${APP_FLAVOR[$module]}" "${APP_ENTRYPOINT[$module]}" "${APP_NAME[$module]}"
}

choose_desktop_platform() {
  if [ -n "$CLI_DEVICE" ]; then
    case "$CLI_DEVICE" in
      linux) echo linux; return 0 ;;
      windows) echo windows; return 0 ;;
    esac
  fi

  # UI vai para stderr: o resultado (linux/windows) é capturado via $(...).
  {
    echo -e "\n${BG_CYAN}${BOLD}     Plataforma Desktop     ${NC}\n"
    echo -e "  ${CYAN}[1]${NC} 🐧 Linux (.AppImage bundle)"
    echo -e "  ${CYAN}[2]${NC} 🪟 Windows (.exe)"
    echo -e "  ${RED}[0]${NC} ❌ Cancelar\n"
  } >&2
  local platform_opt
  platform_opt=$(read_menu_option "👉 Opção [0-2]: ")

  case "$platform_opt" in
    1) echo linux ;;
    2) echo windows ;;
    0|"") return 1 ;;
    *)
      echo -e "${RED}Opção inválida.${NC}" >&2
      return 1
      ;;
  esac
}

validate_desktop_platform() {
  local platform=$1
  local os
  os=$(uname -s)

  case "$platform" in
    linux)
      if [ "$os" != "Linux" ]; then
        echo -e "${YELLOW}Build Linux funciona melhor em um host Linux.${NC}"
        confirm "Continuar mesmo assim?" "n" || return 1
      fi
      check_linux_desktop_prereqs || return 1
      ;;
    windows)
      if [[ "$os" != MINGW* ]] && [[ "$os" != *NT* ]] && [[ "$os" != *Windows* ]]; then
        echo -e "${YELLOW}Build Windows exige Visual Studio no Windows (ou toolchain cross-compile).${NC}"
        confirm "Tentar build Windows mesmo assim?" "n" || return 1
      fi
      ;;
    *)
      echo -e "${RED}Plataforma inválida: ${platform}${NC}"
      return 1
      ;;
  esac
}

move_desktop_bundle() {
  local platform=$1
  local app_name=$2
  local safe_name
  safe_name=$(echo "$app_name" | tr ' ' '_' | tr -cd '[:alnum:]._-')
  local dest_dir="$HOME/Desktop/${safe_name}-${platform}"
  local src_dir=""

  case "$platform" in
    linux)
      src_dir="${ROOT_DIR}/frontend/build/linux/x64/release/bundle"
      ;;
    windows)
      src_dir="${ROOT_DIR}/frontend/build/windows/x64/runner/Release"
      ;;
  esac

  if [ ! -d "$src_dir" ]; then
    echo -e "${RED}Erro: pasta de build não encontrada em ${src_dir}.${NC}"
    return 1
  fi

  mkdir -p "$HOME/Desktop"
  rm -rf "$dest_dir"
  cp -a "$src_dir" "$dest_dir"

  case "$platform" in
    linux)
      echo -e "${GREEN}App Linux copiado para: ${dest_dir}${NC}"
      local linux_bin
      linux_bin=$(find "$dest_dir" -maxdepth 1 -type f -executable ! -name '*.so' | head -1)
      if [ -n "$linux_bin" ]; then
        echo -e "${CYAN}Executável: ${linux_bin}${NC}"
      else
        echo -e "${CYAN}Executável: ${dest_dir}/$(basename "$src_dir")${NC}"
      fi
      echo -e "${CYAN}Para instalar: copie a pasta para ~/Applications e crie um atalho .desktop.${NC}"
      ;;
    windows)
      echo -e "${GREEN}App Windows copiado para: ${dest_dir}${NC}"
      local win_exe
      win_exe=$(find "$dest_dir" -maxdepth 1 -name '*.exe' -print -quit)
      if [ -n "$win_exe" ]; then
        echo -e "${CYAN}Executável: ${win_exe}${NC}"
      else
        echo -e "${CYAN}Executável: ${dest_dir}/flow_os.exe${NC}"
      fi
      echo -e "${CYAN}Distribua a pasta inteira (exe + DLLs).${NC}"
      ;;
  esac
}

build_flutter_desktop() {
  local platform=$1
  local target_file=$2
  local app_name=$3
  local flavor
  flavor=$(get_flavor_arg "$target_file")

  validate_desktop_platform "$platform" || return 1
  check_prereqs flutter || return 1
  echo -e "${GREEN}Gerando executável ${platform} do ${app_name}...${NC}"
  cd "${ROOT_DIR}/frontend" || return 1

  clean_flutter_project || return 1

  [ -n "$flavor" ] && ASSET_FILTER_OWNER_PID="$$" node scripts/filter_assets.js "$flavor" 2>/dev/null || true

  local build_number
  build_number=$(git -C "${ROOT_DIR}" rev-list --count HEAD 2>/dev/null || echo "3")
  local build_status=0

  while true; do
    build_status=0
    flutter build "$platform" --release \
      -t "$target_file" \
      --build-number="$build_number" || build_status=$?

    if [ $build_status -eq 0 ]; then
      break
    fi

    echo -e "${RED}Erro: falha na compilação desktop (${platform}).${NC}"
    if offer_retry_build; then
      echo -e "${YELLOW}Reiniciando build desktop...${NC}"
      continue
    fi

    node scripts/filter_assets.js restore 2>/dev/null || true
    cd "${ROOT_DIR}" || true
    return 1
  done

  node scripts/filter_assets.js restore 2>/dev/null || true
  cd "${ROOT_DIR}" || true

  move_desktop_bundle "$platform" "$app_name"
  pause_menu
}

move_whitelabel_desktop_bundle() {
  local platform=$1
  local slug=$2
  local app_name=$3
  local safe_name
  safe_name=$(echo "${app_name:-$slug}" | tr ' ' '_' | tr -cd '[:alnum:]._-')
  move_desktop_bundle "$platform" "${safe_name}-${slug}"
}

read_whitelabel_app_name() {
  local slug=$1
  node -e "try{console.log(JSON.parse(require('fs').readFileSync('${ROOT_DIR}/frontend/clients/${slug}/config.json','utf8')).app_name||'${slug}')}catch(e){console.log('${slug}')}"
}

build_app_desktop() {
  local module=$1
  local platform
  platform=$(choose_desktop_platform) || return 1
  build_flutter_desktop "$platform" "${APP_ENTRYPOINT[$module]}" "${APP_NAME[$module]}"
}
