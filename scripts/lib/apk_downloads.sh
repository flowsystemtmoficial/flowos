#!/bin/bash

APK_DOWNLOADS_DIR="${ROOT_DIR}/pagina/public/downloads/apks"
APK_MANIFEST_PATH="${ROOT_DIR}/pagina/public/downloads/manifest.json"

_slugify_id() {
  echo "$1" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-+|-+$//g'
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

  local entry_json
  entry_json=$(node -e "
    console.log(JSON.stringify({
      id: process.argv[1],
      slug: process.argv[2],
      name: process.argv[3],
      file: '/downloads/apks/' + process.argv[4],
      versionName: process.argv[5] || null,
      buildNumber: process.argv[6] || null,
      abi: process.argv[7] || null,
      sizeBytes: Number(process.argv[8] || 0),
      featured: process.argv[9] === 'true',
      updatedAt: new Date().toISOString(),
    }))
  " "$entry_id" "$app_id" "$display_name" "$filename" "$version_name" "$build_number" "$abi_label" "$size_bytes" "$featured")

  node "${ROOT_DIR}/scripts/update_apk_manifest.mjs" "$APK_MANIFEST_PATH" "$entry_json"
  echo -e "${GREEN}APK publicado para download: ${APK_DOWNLOADS_DIR}/${filename}${NC}"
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

  if [ -n "$flavor" ]; then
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

  [ "$published" -gt 0 ]
}
