#!/bin/bash
# Velopack: pack + publish Windows releases (GrillFlow white-label)
# Requer: Windows host (ou CI windows-latest), .NET SDK, `dotnet tool install -g vpk`

_VP_ROOT="${ROOT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
VELOPACK_LOCAL_DIR="${_VP_ROOT}/pagina/public/downloads/windows"
VELOPACK_MANIFEST_PATH="${_VP_ROOT}/pagina/public/downloads/windows-manifest.json"
VELOPACK_PUBLIC_BASE_URL="${VELOPACK_PUBLIC_BASE_URL:-${APK_PUBLIC_BASE_URL:-${VPS_API_URL:-https://api.fgaos.com.br}}}"
VELOPACK_UPLOAD_API_URL="${VELOPACK_UPLOAD_API_URL:-${VELOPACK_PUBLIC_BASE_URL%/}/admin/downloads}"

_velopack_slugify() {
  echo "$1" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-+|-+$//g'
}

_velopack_pack_id() {
  local slug
  slug=$(_velopack_slugify "$1")
  echo "com.grillflow.${slug}"
}

_resolve_velopack_token() {
  if [ -n "${APK_UPLOAD_TOKEN:-}" ]; then
    echo "$APK_UPLOAD_TOKEN"
    return 0
  fi
  if [ -n "${MCP_SECRET_TOKEN:-}" ]; then
    echo "$MCP_SECRET_TOKEN"
    return 0
  fi
  local env_file="${_VP_ROOT}/servidor/.env"
  if [ -f "$env_file" ]; then
    local token
    token=$(grep -E '^(APK_UPLOAD_TOKEN|MCP_SECRET_TOKEN)=' "$env_file" | tail -n 1 | cut -d= -f2- | sed -e 's/^"//' -e 's/"$//' -e "s/^'//" -e "s/'$//")
    if [ -n "$token" ]; then
      echo "$token"
      return 0
    fi
  fi
  return 1
}

ensure_vpk_cli() {
  if command -v vpk >/dev/null 2>&1; then
    return 0
  fi
  if ! command -v dotnet >/dev/null 2>&1; then
    echo -e "${RED}dotnet SDK ausente. Instale .NET 8+ e rode: dotnet tool install -g vpk${NC}"
    return 1
  fi
  echo -e "${CYAN}Instalando vpk (dotnet tool)...${NC}"
  dotnet tool update -g vpk || dotnet tool install -g vpk || return 1
  export PATH="$PATH:$HOME/.dotnet/tools"
  command -v vpk >/dev/null 2>&1
}

find_windows_release_dir() {
  local dir="${_VP_ROOT}/frontend/build/windows/x64/runner/Release"
  if [ -d "$dir" ]; then
    echo "$dir"
    return 0
  fi
  return 1
}

find_windows_main_exe() {
  local release_dir="$1"
  local preferred="$2"
  if [ -n "$preferred" ] && [ -f "${release_dir}/${preferred}.exe" ]; then
    echo "${preferred}.exe"
    return 0
  fi
  local exe
  exe=$(find "$release_dir" -maxdepth 1 -name '*.exe' ! -name 'CrashpadHandler.exe' | head -n 1)
  if [ -n "$exe" ]; then
    basename "$exe"
    return 0
  fi
  return 1
}

read_client_version() {
  local slug="$1"
  local cfg="${_VP_ROOT}/frontend/clients/${slug}/config.json"
  if [ ! -f "$cfg" ]; then
    echo "1.0.0"
    return 0
  fi
  node -e "
    const c=JSON.parse(require('fs').readFileSync(process.argv[1],'utf8'));
    const name=(c.version_name||'1.0.0').toString().trim();
    const code=(c.version_code||'').toString().trim();
    // Velopack exige semver X.Y.Z — se version_name já for semver, usa; senão 1.0.{code}
    if (/^\d+\.\d+\.\d+$/.test(name)) console.log(name);
    else if (code) console.log('1.0.'+code);
    else console.log('1.0.0');
  " "$cfg"
}

read_client_app_name() {
  local slug="$1"
  node -e "try{console.log(JSON.parse(require('fs').readFileSync('${_VP_ROOT}/frontend/clients/${slug}/config.json','utf8')).app_name||'${slug}')}catch(e){console.log('${slug}')}"
}

velopack_update_url() {
  local slug
  slug=$(_velopack_slugify "$1")
  echo "${VELOPACK_PUBLIC_BASE_URL%/}/downloads/windows/${slug}/"
}

# Baixa releases anteriores (para delta) antes de empacotar
download_previous_velopack_releases() {
  local slug="$1"
  local out_dir="$2"
  local url
  url=$(velopack_update_url "$slug")
  mkdir -p "$out_dir"
  if ! command -v vpk >/dev/null 2>&1; then
    return 0
  fi
  echo -e "${CYAN}Baixando releases anteriores de ${url}...${NC}"
  (cd "$out_dir" && vpk download http --url "$url" --outputDir "$out_dir" --channel win 2>/dev/null) || \
    echo -e "${YELLOW}Sem releases anteriores (primeira publicação ok).${NC}"
}

pack_velopack_windows() {
  local slug="$1"
  local release_dir="${2:-}"
  local version="${3:-}"
  local app_name="${4:-}"
  local main_exe_base="${5:-}"

  slug=$(_velopack_slugify "$slug")
  ensure_vpk_cli || return 1

  if [ -z "$release_dir" ]; then
    release_dir=$(find_windows_release_dir) || {
      echo -e "${RED}Pasta Release Windows não encontrada. Rode o build windows primeiro.${NC}"
      return 1
    }
  fi

  if [ -z "$version" ]; then
    version=$(read_client_version "$slug")
  fi
  if [ -z "$app_name" ]; then
    app_name=$(read_client_app_name "$slug")
  fi

  local main_exe
  main_exe=$(find_windows_main_exe "$release_dir" "$main_exe_base") || {
    echo -e "${RED}Nenhum .exe em ${release_dir}${NC}"
    return 1
  }

  local pack_id
  pack_id=$(_velopack_pack_id "$slug")
  local pack_out="${_VP_ROOT}/frontend/build/velopack/${slug}"
  mkdir -p "$pack_out"

  download_previous_velopack_releases "$slug" "$pack_out"

  echo -e "${GREEN}Velopack pack: id=${pack_id} v=${version} exe=${main_exe}${NC}"
  echo -e "${CYAN}  source: ${release_dir}${NC}"
  echo -e "${CYAN}  output: ${pack_out}${NC}"

  # --packDir aponta para a pasta Release; --outputDir guarda RELEASES + Setup
  vpk pack \
    --packId "$pack_id" \
    --packVersion "$version" \
    --packDir "$release_dir" \
    --mainExe "$main_exe" \
    --packTitle "$app_name" \
    --packAuthors "FGA OS" \
    --outputDir "$pack_out" \
    --channel win \
    --skipVeloAppCheck \
    || return 1

  echo -e "${GREEN}✅ Pacote Velopack em: ${pack_out}${NC}"
  ls -la "$pack_out" | head -n 30
}

_upload_velopack_file() {
  local slug="$1"
  local local_file="$2"
  local entry_json="${3:-}"

  if [ "${SKIP_APK_VPS_UPLOAD:-0}" = "1" ]; then
    echo -e "${YELLOW}Upload pulado (SKIP_APK_VPS_UPLOAD=1)${NC}"
    return 0
  fi

  local token
  if ! token=$(_resolve_velopack_token); then
    echo -e "${YELLOW}Sem token — arquivo só local: $(basename "$local_file")${NC}"
    return 1
  fi

  local filename
  filename=$(basename "$local_file")
  local tmp_resp
  tmp_resp=$(mktemp)
  local http_code
  local curl_args=(
    -sS -o "$tmp_resp" -w "%{http_code}"
    --connect-timeout 20 --max-time 900
    -X POST
    -H "Authorization: Bearer ${token}"
    -F "file=@${local_file};type=application/octet-stream"
    -F "slug=${slug}"
    -F "filename=${filename}"
  )
  if [ -n "$entry_json" ]; then
    curl_args+=(-F "entry=${entry_json}")
  fi

  http_code=$(curl "${curl_args[@]}" "${VELOPACK_UPLOAD_API_URL}/windows" || echo "000")
  if [ "$http_code" = "200" ] || [ "$http_code" = "201" ]; then
    echo -e "${GREEN}  ↑ ${filename}${NC}"
    rm -f "$tmp_resp"
    return 0
  fi
  echo -e "${YELLOW}  Falha ${filename} (HTTP ${http_code}): $(head -c 200 "$tmp_resp")${NC}"
  rm -f "$tmp_resp"
  return 1
}

publish_velopack_windows() {
  local slug="$1"
  local pack_dir="${2:-}"
  local version="${3:-}"
  local app_name="${4:-}"

  slug=$(_velopack_slugify "$slug")
  if [ -z "$pack_dir" ]; then
    pack_dir="${_VP_ROOT}/frontend/build/velopack/${slug}"
  fi
  if [ ! -d "$pack_dir" ]; then
    echo -e "${RED}Pasta Velopack ausente: ${pack_dir}${NC}"
    return 1
  fi
  if [ -z "$version" ]; then
    version=$(read_client_version "$slug")
  fi
  if [ -z "$app_name" ]; then
    app_name=$(read_client_app_name "$slug")
  fi

  local local_mirror="${VELOPACK_LOCAL_DIR}/${slug}"
  mkdir -p "$local_mirror"
  cp -a "$pack_dir"/. "$local_mirror"/

  local update_url
  update_url=$(velopack_update_url "$slug")
  local setup_file=""
  setup_file=$(find "$pack_dir" -maxdepth 1 \( -name '*-Setup.exe' -o -name '*Setup.exe' -o -name '*.exe' \) | head -n 1)
  local setup_url=""
  if [ -n "$setup_file" ]; then
    setup_url="${update_url}$(basename "$setup_file")"
  fi

  local entry_json
  entry_json=$(node -e "
    console.log(JSON.stringify({
      id: process.argv[1],
      slug: process.argv[1],
      name: process.argv[2],
      versionName: process.argv[3],
      updateUrl: process.argv[4],
      setupUrl: process.argv[5] || null,
      packId: process.argv[6],
      platform: 'windows',
      updatedAt: new Date().toISOString(),
    }))
  " "$slug" "$app_name" "$version" "$update_url" "$setup_url" "$(_velopack_pack_id "$slug")")

  mkdir -p "$(dirname "$VELOPACK_MANIFEST_PATH")"
  node "${_VP_ROOT}/scripts/update_apk_manifest.mjs" "$VELOPACK_MANIFEST_PATH" "$entry_json"

  echo -e "${CYAN}Publicando releases Velopack → ${update_url}${NC}"
  local f uploaded=0
  local last_file=""
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    [ -f "$f" ] || continue
    last_file="$f"
  done < <(find "$pack_dir" -maxdepth 1 -type f | sort)

  while IFS= read -r f; do
    [ -z "$f" ] && continue
    [ -f "$f" ] || continue
    if [ "$f" = "$last_file" ]; then
      _upload_velopack_file "$slug" "$f" "$entry_json" && uploaded=$((uploaded + 1))
    else
      _upload_velopack_file "$slug" "$f" && uploaded=$((uploaded + 1))
    fi
  done < <(find "$pack_dir" -maxdepth 1 -type f | sort)

  echo -e "${GREEN}✅ Velopack publicado (${uploaded} arquivos)${NC}"
  echo -e "${GREEN}📲 Update URL: ${update_url}${NC}"
  if [ -n "$setup_url" ]; then
    echo -e "${GREEN}💿 Setup (1ª instalação): ${setup_url}${NC}"
  fi
  [ "$uploaded" -gt 0 ]
}

# Build WL windows + pack + publish (deve rodar em host Windows)
grillflow_build_whitelabel_velopack() {
  resolve_grill_organization_slug || return 1
  configure_grillflow_whitelabel_backend || return 1

  local os
  os=$(uname -s 2>/dev/null || echo unknown)
  if [[ "$os" != MINGW* ]] && [[ "$os" != *NT* ]] && [[ "$os" != *Windows* ]] && [[ "${FORCE_VELOPACK_ON_LINUX:-0}" != "1" ]]; then
    echo -e "${YELLOW}Velopack pack/build Windows precisa de host Windows (CI ou PC).${NC}"
    echo -e "${CYAN}No GitHub: workflow build-grillflow-windows-velopack.yml${NC}"
    echo -e "${CYAN}Ou rode em um PC Windows:${NC}"
    echo -e "  ./run.sh grillflow wl-velopack -s ${WL_SLUG} --backend vps"
    echo ""
    echo -e "${CYAN}Alternativa: buildar no Windows e só publicar daqui:${NC}"
    echo -e "  ./run.sh grillflow velopack-publish -s ${WL_SLUG}"
    pause_menu
    return 1
  fi

  echo -e "${GREEN}Gerando Windows + Velopack para '${WL_SLUG}'...${NC}"
  cd "${ROOT_DIR}/frontend" || return 1
  ./build_client.sh "$WL_SLUG" windows --ecosystem grillflow
  local build_status=$?
  cd "${ROOT_DIR}" || true
  [ $build_status -eq 0 ] || { pause_menu; return 1; }

  local app_name version binary
  app_name=$(read_whitelabel_app_name "$WL_SLUG")
  version=$(read_client_version "$WL_SLUG")
  binary=$(node -e "
    const s='${WL_SLUG}'.toLowerCase().replace(/[^a-z0-9_]+/g,'_').replace(/^_|_$/g,'');
    console.log(s||'flow_os');
  ")

  pack_velopack_windows "$WL_SLUG" "" "$version" "$app_name" "$binary" || {
    pause_menu
    return 1
  }
  publish_velopack_windows "$WL_SLUG" "" "$version" "$app_name" || {
    pause_menu
    return 1
  }

  local dest="$HOME/Desktop/${WL_SLUG}-Setup"
  mkdir -p "$HOME/Desktop"
  local setup
  setup=$(find "${ROOT_DIR}/frontend/build/velopack/${WL_SLUG}" -maxdepth 1 -name '*Setup*.exe' | head -n 1)
  if [ -n "$setup" ]; then
    cp "$setup" "${dest}.exe" 2>/dev/null || cp "$setup" "$HOME/Desktop/$(basename "$setup")"
    echo -e "${GREEN}Setup copiado para Desktop${NC}"
  fi
  pause_menu
}

grillflow_velopack_publish_only() {
  resolve_grill_organization_slug || return 1
  local app_name version
  app_name=$(read_whitelabel_app_name "$WL_SLUG")
  version=$(read_client_version "$WL_SLUG")
  publish_velopack_windows "$WL_SLUG" "" "$version" "$app_name"
  pause_menu
}
