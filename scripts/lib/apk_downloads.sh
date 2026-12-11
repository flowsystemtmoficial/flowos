#!/bin/bash

_APK_ROOT="${ROOT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
APK_DOWNLOADS_DIR="${_APK_ROOT}/pagina/public/downloads/apks"
APK_ICONS_DIR="${_APK_ROOT}/pagina/public/downloads/icons"
APK_MANIFEST_PATH="${_APK_ROOT}/pagina/public/downloads/manifest.json"
APK_PUBLIC_BASE_URL="${APK_PUBLIC_BASE_URL:-${VPS_API_URL:-https://api.fgaos.com.br}}"
APK_DOWNLOAD_PAGE_URL="${APK_DOWNLOAD_PAGE_URL:-${PAGINA_VERCEL_URL:-https://pagina-fitflow.vercel.app}/baixar}"
APK_UPLOAD_API_URL="${APK_UPLOAD_API_URL:-${APK_PUBLIC_BASE_URL%/}/admin/downloads}"

_slugify_id() {
  echo "$1" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-+|-+$//g'
}

_resolve_apk_upload_token() {
  if [ -n "${APK_UPLOAD_TOKEN:-}" ]; then
    echo "$APK_UPLOAD_TOKEN"
    return 0
  fi
  if [ -n "${MCP_SECRET_TOKEN:-}" ]; then
    echo "$MCP_SECRET_TOKEN"
    return 0
  fi
  local env_file="${_APK_ROOT}/servidor/.env"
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

_upload_apk_https() {
  local local_file="$1"
  local remote_name="$2"
  local entry_json="${3:-}"

  if [ "${SKIP_APK_VPS_UPLOAD:-0}" = "1" ]; then
    echo -e "${YELLOW}Upload VPS pulado (SKIP_APK_VPS_UPLOAD=1)${NC}"
    return 0
  fi

  if ! command -v curl >/dev/null 2>&1; then
    echo -e "${YELLOW}curl indisponível — APK ficou só local.${NC}"
    return 1
  fi

  local token
  if ! token=$(_resolve_apk_upload_token); then
    echo -e "${YELLOW}Sem APK_UPLOAD_TOKEN/MCP_SECRET_TOKEN — APK local ok, upload HTTPS pulado.${NC}"
    return 1
  fi

  echo -e "${CYAN}☁️  Enviando APK via HTTPS (${APK_UPLOAD_API_URL}/apk)...${NC}"

  local tmp_resp
  tmp_resp=$(mktemp)
  local http_code
  local curl_args=(
    -sS
    -o "$tmp_resp"
    -w "%{http_code}"
    --connect-timeout 20
    --max-time 900
    -X POST
    -H "Authorization: Bearer ${token}"
    -F "file=@${local_file};type=application/vnd.android.package-archive"
    -F "filename=${remote_name}"
  )
  if [ -n "$entry_json" ]; then
    curl_args+=(-F "entry=${entry_json}")
  fi

  http_code=$(curl "${curl_args[@]}" "${APK_UPLOAD_API_URL}/apk" || echo "000")

  if [ "$http_code" = "200" ] || [ "$http_code" = "201" ]; then
    echo -e "${GREEN}✅ APK na VPS: ${APK_PUBLIC_BASE_URL}/downloads/apks/${remote_name}${NC}"
    rm -f "$tmp_resp"
    return 0
  fi

  echo -e "${YELLOW}Falha upload HTTPS (HTTP ${http_code}): $(head -c 300 "$tmp_resp" 2>/dev/null)${NC}"
  rm -f "$tmp_resp"
  return 1
}

_resolve_client_icon() {
  local slug="$1"
  local dir="${_APK_ROOT}/frontend/clients/${slug}"
  if [ -f "${dir}/icon.png" ]; then
    echo "${dir}/icon.png"
    return 0
  fi
  if [ -f "${dir}/icon-transparent.png" ]; then
    echo "${dir}/icon-transparent.png"
    return 0
  fi
  return 1
}

_stage_client_icon() {
  local slug="$1"
  local src="$2"
  mkdir -p "$APK_ICONS_DIR"
  local dest="${APK_ICONS_DIR}/${slug}.png"
  if command -v convert >/dev/null 2>&1; then
    convert "$src" -resize '192x192>' -strip "png:${dest}" 2>/dev/null || cp "$src" "$dest"
  else
    cp "$src" "$dest"
  fi
  echo "$dest"
}

_upload_icon_https() {
  local local_file="$1"
  local remote_name="$2"

  if [ "${SKIP_APK_VPS_UPLOAD:-0}" = "1" ]; then
    return 0
  fi
  if [ ! -f "$local_file" ]; then
    return 1
  fi
  if ! command -v curl >/dev/null 2>&1; then
    return 1
  fi

  local token
  if ! token=$(_resolve_apk_upload_token); then
    return 1
  fi

  echo -e "${CYAN}☁️  Enviando ícone (${APK_UPLOAD_API_URL}/icon)...${NC}"

  local tmp_resp
  tmp_resp=$(mktemp)
  local http_code
  http_code=$(curl -sS \
    -o "$tmp_resp" \
    -w "%{http_code}" \
    --connect-timeout 15 --max-time 60 \
    -X POST \
    -H "Authorization: Bearer ${token}" \
    -F "file=@${local_file};type=image/png" \
    -F "filename=${remote_name}" \
    "${APK_UPLOAD_API_URL}/icon" || echo "000")

  if [ "$http_code" = "200" ] || [ "$http_code" = "201" ]; then
    echo -e "${GREEN}✅ Ícone na VPS: ${APK_PUBLIC_BASE_URL}/downloads/icons/${remote_name}${NC}"
    rm -f "$tmp_resp"
    return 0
  fi
  echo -e "${YELLOW}Ícone HTTPS falhou (HTTP ${http_code}): $(head -c 200 "$tmp_resp" 2>/dev/null)${NC}"
  rm -f "$tmp_resp"
  return 1
}

# Copia icon.png do cliente para /baixar e devolve a URL pública (ou vazio).
_publish_client_icon() {
  local app_id="$1"
  local src dest
  if ! src=$(_resolve_client_icon "$app_id"); then
    return 1
  fi
  dest=$(_stage_client_icon "$app_id" "$src")
  _upload_icon_https "$dest" "${app_id}.png" >&2 || true
  echo "${APK_PUBLIC_BASE_URL%/}/downloads/icons/${app_id}.png"
}

_upload_manifest_https() {
  if [ "${SKIP_APK_VPS_UPLOAD:-0}" = "1" ]; then
    return 0
  fi
  if [ ! -f "$APK_MANIFEST_PATH" ]; then
    return 1
  fi
  if ! command -v curl >/dev/null 2>&1; then
    return 1
  fi

  local token
  if ! token=$(_resolve_apk_upload_token); then
    return 1
  fi

  local http_code
  http_code=$(curl -sS -o /dev/null -w "%{http_code}" \
    --connect-timeout 15 --max-time 60 \
    -X PUT \
    -H "Authorization: Bearer ${token}" \
    -H "Content-Type: application/json" \
    --data-binary @"$APK_MANIFEST_PATH" \
    "${APK_UPLOAD_API_URL}/manifest" || echo "000")

  if [ "$http_code" = "200" ]; then
    echo -e "${GREEN}✅ Manifest sincronizado na VPS${NC}"
    return 0
  fi
  echo -e "${YELLOW}Manifest HTTPS falhou (HTTP ${http_code})${NC}"
  return 1
}

# OTA white-label: POST /admin/downloads/android → android/{slug}/app.apk + latest.json
_upload_android_ota_https() {
  local local_file="$1"
  local slug="$2"
  local version_name="${3:-}"
  local version_code="${4:-}"
  local force="${5:-false}"

  if [ "${SKIP_APK_VPS_UPLOAD:-0}" = "1" ]; then
    echo -e "${YELLOW}Upload OTA Android pulado (SKIP_APK_VPS_UPLOAD=1)${NC}"
    return 0
  fi

  if [ ! -f "$local_file" ]; then
    echo -e "${YELLOW}OTA Android: APK ausente (${local_file})${NC}"
    return 1
  fi

  slug=$(_slugify_id "$slug")
  if [ -z "$slug" ]; then
    echo -e "${YELLOW}OTA Android: slug inválido${NC}"
    return 1
  fi

  if [ -z "$version_code" ] || ! [[ "$version_code" =~ ^[0-9]+$ ]]; then
    echo -e "${YELLOW}OTA Android: version_code inválido (${version_code}) — pulado${NC}"
    return 1
  fi

  if [ -z "$version_name" ]; then
    version_name="$version_code"
  fi

  if ! command -v curl >/dev/null 2>&1; then
    echo -e "${YELLOW}curl indisponível — OTA Android pulado.${NC}"
    return 1
  fi

  local token
  if ! token=$(_resolve_apk_upload_token); then
    echo -e "${YELLOW}Sem APK_UPLOAD_TOKEN/MCP_SECRET_TOKEN — OTA Android pulado.${NC}"
    return 1
  fi

  echo -e "${CYAN}☁️  Enviando OTA Android (${APK_UPLOAD_API_URL}/android)...${NC}"

  local tmp_resp
  tmp_resp=$(mktemp)
  local http_code
  http_code=$(curl -sS \
    -o "$tmp_resp" \
    -w "%{http_code}" \
    --connect-timeout 20 \
    --max-time 900 \
    -X POST \
    -H "Authorization: Bearer ${token}" \
    -F "file=@${local_file};type=application/vnd.android.package-archive" \
    -F "slug=${slug}" \
    -F "versionCode=${version_code}" \
    -F "versionName=${version_name}" \
    -F "force=${force}" \
    "${APK_UPLOAD_API_URL}/android" || echo "000")

  if [ "$http_code" = "200" ] || [ "$http_code" = "201" ]; then
    echo -e "${GREEN}✅ OTA Android: ${APK_PUBLIC_BASE_URL}/downloads/android/${slug}/latest.json${NC}"
    rm -f "$tmp_resp"
    return 0
  fi

  echo -e "${YELLOW}Falha OTA Android (HTTP ${http_code}): $(head -c 300 "$tmp_resp" 2>/dev/null)${NC}"
  rm -f "$tmp_resp"
  return 1
}

publish_apk_for_download() {
  local source_apk="$1"
  local app_id="$2"
  local display_name="$3"
  local version_name="${4:-}"
  local build_number="${5:-}"
  local abi_label="${6:-}"
  local featured="${7:-false}"

  if [ ! -f "$source_apk" ]; then
    echo -e "${YELLOW}APK não publicado (arquivo ausente): ${source_apk}${NC}"
    return 1
  fi

  app_id=$(_slugify_id "$app_id")
  mkdir -p "$APK_DOWNLOADS_DIR"

  local entry_id="$app_id"
  local filename="${app_id}.apk"
  if [ -n "$abi_label" ]; then
    entry_id="${app_id}-${abi_label}"
    filename="${app_id}-${abi_label}.apk"
  fi

  cp "$source_apk" "${APK_DOWNLOADS_DIR}/${filename}"

  local size_bytes
  size_bytes=$(stat -c%s "$source_apk" 2>/dev/null || stat -f%z "$source_apk" 2>/dev/null || echo "0")

  local public_file="${APK_PUBLIC_BASE_URL%/}/downloads/apks/${filename}"
  local logo_url=""
  logo_url=$(_publish_client_icon "$app_id") || logo_url=""

  local entry_json
  entry_json=$(node -e "
    console.log(JSON.stringify({
      id: process.argv[1],
      slug: process.argv[2],
      name: process.argv[3],
      file: process.argv[4],
      versionName: process.argv[5] || null,
      buildNumber: process.argv[6] || null,
      abi: process.argv[7] || null,
      sizeBytes: Number(process.argv[8] || 0),
      featured: process.argv[9] === 'true',
      logo: process.argv[10] || null,
      updatedAt: new Date().toISOString(),
    }))
  " "$entry_id" "$app_id" "$display_name" "$public_file" "$version_name" "$build_number" "$abi_label" "$size_bytes" "$featured" "$logo_url")

  node "${_APK_ROOT}/scripts/update_apk_manifest.mjs" "$APK_MANIFEST_PATH" "$entry_json"
  echo -e "${GREEN}APK publicado local: ${APK_DOWNLOADS_DIR}/${filename}${NC}"

  _upload_apk_https "${APK_DOWNLOADS_DIR}/${filename}" "$filename" "$entry_json" || true

  # Feed OTA só no APK "principal" (sem sufixo ABI) — 1 APK por CT
  if [ -z "$abi_label" ] && [ -n "$build_number" ]; then
    _upload_android_ota_https \
      "${APK_DOWNLOADS_DIR}/${filename}" \
      "$app_id" \
      "$version_name" \
      "$build_number" \
      "${APK_OTA_FORCE:-false}" || true
  fi
}

publish_apk_outputs() {
  local output_dir="$1"
  local app_id="$2"
  local display_name="$3"
  local flavor="${4:-}"
  local version_name="${5:-}"
  local build_number="${6:-}"
  local featured="${7:-false}"

  local published=0
  local apk candidate abi

  # Preferência WhatsApp: arm64 como slug.apk (sem sufixo). Demais ABIs só se APK_PUBLISH_ALL_ABIS=1.
  local prefer_abi="${APK_PUBLISH_ABI:-arm64-v8a}"
  local publish_all_abis="${APK_PUBLISH_ALL_ABIS:-0}"

  if [ -n "$flavor" ]; then
    local arm64_apk=""
    local fat_apk=""
    while IFS= read -r apk; do
      [ -z "$apk" ] && continue
      local base
      base=$(basename "$apk")
      if [[ "$base" == "app-${flavor}-${prefer_abi}-release.apk" ]]; then
        arm64_apk="$apk"
      elif [[ "$base" == "app-${flavor}-release.apk" ]]; then
        fat_apk="$apk"
      fi
    done < <(find "$output_dir" -maxdepth 1 -name "app-${flavor}*-release.apk" 2>/dev/null | sort)

    if [ -n "$arm64_apk" ]; then
      # Link limpo: ctfenix.apk = arm64
      publish_apk_for_download "$arm64_apk" "$app_id" "$display_name" "$version_name" "$build_number" "" "$featured" && published=$((published + 1))
      if [ "$publish_all_abis" = "1" ]; then
        while IFS= read -r apk; do
          [ -z "$apk" ] && continue
          [ "$apk" = "$arm64_apk" ] && continue
          abi=""
          if [[ "$(basename "$apk")" =~ app-${flavor}-(.*)-release\.apk ]]; then
            abi="${BASH_REMATCH[1]}"
          fi
          [ -n "$abi" ] && [ "$abi" != "release" ] && \
            publish_apk_for_download "$apk" "$app_id" "$display_name" "$version_name" "$build_number" "$abi" "false" && published=$((published + 1))
        done < <(find "$output_dir" -maxdepth 1 -name "app-${flavor}*-release.apk" 2>/dev/null | sort)
      fi
    elif [ -n "$fat_apk" ]; then
      publish_apk_for_download "$fat_apk" "$app_id" "$display_name" "$version_name" "$build_number" "" "$featured" && published=$((published + 1))
    else
      while IFS= read -r apk; do
        [ -z "$apk" ] && continue
        abi=""
        if [[ "$(basename "$apk")" =~ app-${flavor}-(.*)-release\.apk ]]; then
          abi="${BASH_REMATCH[1]}"
        fi
        if [ -n "$abi" ] && [ "$abi" != "release" ]; then
          publish_apk_for_download "$apk" "$app_id" "$display_name" "$version_name" "$build_number" "$abi" "$featured" && published=$((published + 1))
        else
          publish_apk_for_download "$apk" "$app_id" "$display_name" "$version_name" "$build_number" "" "$featured" && published=$((published + 1))
        fi
      done < <(find "$output_dir" -maxdepth 1 -name "app-${flavor}*-release.apk" 2>/dev/null | sort)
    fi
  fi

  if [ "$published" -eq 0 ]; then
    for candidate in \
      "$output_dir/app-release.apk" \
      "$output_dir/app-arm64-v8a-release.apk"; do
      if [ -f "$candidate" ]; then
        abi=""
        if [[ "$(basename "$candidate")" =~ app-(.*)-release\.apk ]]; then
          abi="${BASH_REMATCH[1]}"
          [ "$abi" = "release" ] && abi=""
        fi
        publish_apk_for_download "$candidate" "$app_id" "$display_name" "$version_name" "$build_number" "$abi" "$featured" && published=$((published + 1))
      fi
    done
  fi

  if [ "$published" -eq 0 ]; then
    apk=$(find "$output_dir" -maxdepth 1 -name "*.apk" | head -n 1)
    if [ -n "$apk" ]; then
      publish_apk_for_download "$apk" "$app_id" "$display_name" "$version_name" "$build_number" "" "$featured" && published=$((published + 1))
    fi
  fi

  if [ "$published" -gt 0 ]; then
    _upload_manifest_https || true
    local slug
    slug=$(_slugify_id "$app_id")
    echo -e "${GREEN}📲 /baixar (site): ${APK_DOWNLOAD_PAGE_URL}?app=${slug}${NC}"
    echo -e "${GREEN}📲 APK catálogo:  ${APK_PUBLIC_BASE_URL%/}/downloads/apks/${slug}.apk${NC}"
    if [ -n "$build_number" ]; then
      echo -e "${GREEN}📲 Feed OTA:      ${APK_PUBLIC_BASE_URL%/}/downloads/android/${slug}/latest.json${NC}"
    else
      echo -e "${YELLOW}⚠️  OTA pulado (version_code vazio no config do cliente)${NC}"
    fi
    echo -e "${CYAN}   Lista no site: rode a ação \"Deploy Vercel\" do módulo \"Site (Next.js)\" no dashboard nativo${NC}"
  fi

  [ "$published" -gt 0 ]
}

# Lê/grava version_name + version_code em frontend/clients/<slug>/config.json
# Interativo: manter / +1 no code / definir manual. Não-interativo: não altera.
prompt_client_apk_version() {
  local slug="$1"
  local cfg="${_APK_ROOT}/frontend/clients/${slug}/config.json"

  if [ ! -f "$cfg" ]; then
    echo -e "${YELLOW}Config ausente: ${cfg}${NC}"
    return 1
  fi

  local cur_name cur_code
  cur_name=$(node -e "try{const c=JSON.parse(require('fs').readFileSync(process.argv[1],'utf8'));console.log(c.version_name||'1.0.0')}catch(e){console.log('1.0.0')}" "$cfg")
  cur_code=$(node -e "try{const c=JSON.parse(require('fs').readFileSync(process.argv[1],'utf8'));console.log(String(c.version_code||'1'))}catch(e){console.log('1')}" "$cfg")

  echo -e "${CYAN}Versão do APK (${slug}): ${cur_name} (code ${cur_code})${NC}"
  echo -e "${CYAN}Após o build: envia para /baixar + feed OTA.${NC}"

  if [ "${NON_INTERACTIVE:-false}" = true ]; then
    echo -e "${YELLOW}Não-interativo: mantendo versão do config.${NC}"
    return 0
  fi

  echo -e "  ${CYAN}[1]${NC} Manter ${cur_name} / ${cur_code}"
  echo -e "  ${CYAN}[2]${NC} Incrementar version_code → $((cur_code + 1))"
  echo -e "  ${CYAN}[3]${NC} Definir version_name e version_code"
  local opt
  read -r -p "👉 Versão [1-3] (padrão 2): " opt
  opt="${opt:-2}"

  local new_name="$cur_name"
  local new_code="$cur_code"
  case "$opt" in
    1) ;;
    2) new_code=$((cur_code + 1)) ;;
    3)
      read -r -p "version_name [${cur_name}]: " new_name
      new_name="${new_name:-$cur_name}"
      read -r -p "version_code [$((cur_code + 1))]: " new_code
      new_code="${new_code:-$((cur_code + 1))}"
      ;;
    *)
      echo -e "${YELLOW}Opção inválida — mantendo versão.${NC}"
      return 0
      ;;
  esac

  if ! [[ "$new_code" =~ ^[0-9]+$ ]]; then
    echo -e "${RED}version_code inválido: ${new_code}${NC}"
    return 1
  fi

  if [ "$new_name" = "$cur_name" ] && [ "$new_code" = "$cur_code" ]; then
    return 0
  fi

  node -e "
    const fs = require('fs');
    const p = process.argv[1];
    const c = JSON.parse(fs.readFileSync(p, 'utf8'));
    c.version_name = process.argv[2];
    c.version_code = String(process.argv[3]);
    fs.writeFileSync(p, JSON.stringify(c, null, 2) + '\n');
  " "$cfg" "$new_name" "$new_code"
  echo -e "${GREEN}Config atualizado: ${new_name} (code ${new_code})${NC}"
}
