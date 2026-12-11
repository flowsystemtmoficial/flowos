#!/bin/bash
# ==============================================================================
# Script de Compilação White Label - FitFlow / GrillFlow / BarberFlow
# ==============================================================================
# Uso:
#   ./build_client.sh <nome_do_cliente> [apk|appbundle|run|run-web|linux|windows] [--ecosystem fitflow|grillflow|barberflow|autoflow]
#
# Exemplos:
#   ./build_client.sh ctjhowntopteam apk
#   ./build_client.sh meu_restaurante apk --ecosystem grillflow
# ==============================================================================

CLIENT_NAME=$1
BUILD_TYPE=${2:-apk}
WL_ECOSYSTEM="${WL_ECOSYSTEM:-fitflow}"

shift 2 2>/dev/null || true
while [[ $# -gt 0 ]]; do
  case "$1" in
    --ecosystem)
      WL_ECOSYSTEM="$2"
      shift 2
      ;;
    fitflow|grillflow|barberflow|autoflow)
      WL_ECOSYSTEM="$1"
      shift
      ;;
    *)
      shift
      ;;
  esac
done

if [ -z "$CLIENT_NAME" ]; then
  echo "❌ Erro: Nome do cliente não especificado."
  echo "Uso: $0 <nome_do_cliente> [apk|appbundle|run|run-web|linux|windows] [--ecosystem fitflow|grillflow|barberflow|autoflow]"
  exit 1
fi

case "$BUILD_TYPE" in
  apk|appbundle|run|run-web|linux|windows) ;;
  *)
    echo "❌ Tipo de build inválido: $BUILD_TYPE"
    echo "Uso: $0 <nome_do_cliente> [apk|appbundle|run|run-web|linux|windows] [--ecosystem fitflow|grillflow|barberflow|autoflow]"
    exit 1
    ;;
esac

case "$WL_ECOSYSTEM" in
  fitflow)
    WL_API_PATH="/api/fitflow/whitelabel/config"
    ENTRYPOINT="lib/main_fitflow.dart"
    FLAVOR="fitflow"
    DEFAULT_PACKAGE_ID="com.fightflow.fightflow_app"
    LOGIN_VIDEO_PATH="assets/images/video_login.mp4"
    LAUNCHER_ICONS_YAML="flutter_launcher_icons-fitflow.yaml"
    ;;
  grillflow)
    WL_API_PATH="/api/grillflow/whitelabel/config"
    ENTRYPOINT="lib/main_grillflow.dart"
    FLAVOR="grillflow"
    DEFAULT_PACKAGE_ID="com.example.flow_os.grillflow"
    LOGIN_VIDEO_PATH="assets/videos/grillflow_login.mp4"
    LAUNCHER_ICONS_YAML="flutter_launcher_icons-grillflow.yaml"
    ;;
  barberflow)
    WL_API_PATH="/api/barberflow/whitelabel/config"
    ENTRYPOINT="lib/main_barber.dart"
    FLAVOR="barberflow"
    DEFAULT_PACKAGE_ID="com.example.flow_os"
    LOGIN_VIDEO_PATH="assets/videos/abertura-agendaOS.mp4"
    LAUNCHER_ICONS_YAML="flutter_launcher_icons-barberflow.yaml"
    ;;
  autoflow)
    WL_API_PATH="/api/autoflow/whitelabel/config"
    ENTRYPOINT="lib/main_autoflow.dart"
    FLAVOR="autoflow"
    DEFAULT_PACKAGE_ID="com.autoflow.autoflow_app"
    LOGIN_VIDEO_PATH="assets/videos/autoflow_login.mp4"
    LAUNCHER_ICONS_YAML="flutter_launcher_icons-autoflow.yaml"
    ;;
  *)
    echo "❌ Ecossistema inválido: $WL_ECOSYSTEM (use fitflow, grillflow, barberflow ou autoflow)"
    exit 1
    ;;
esac

FLAVOR_RES_DIR="android/app/src/${FLAVOR}/res"
FLAVOR_RES_BACKUP="android/app/src/${FLAVOR}/res.whitelabel.backup"
CLIENT_STRINGS_PATH="android/app/src/${FLAVOR}/res/values/strings.xml"

CONFIG_PATH="clients/$CLIENT_NAME/config.json"
mkdir -p "clients/$CLIENT_NAME"

API_URL=${FLOWOS_API_URL:-"http://localhost:4000"}
echo "🌐 [$WL_ECOSYSTEM] Obtendo configuração de $API_URL..."
curl -k -L -s -f "$API_URL${WL_API_PATH}?slug=$CLIENT_NAME" > "$CONFIG_PATH.tmp"

if [ $? -eq 0 ] && [ -s "$CONFIG_PATH.tmp" ]; then
  mv "$CONFIG_PATH.tmp" "$CONFIG_PATH"
  echo "📥 Configuração salva em: $CONFIG_PATH"
else
  rm -f "$CONFIG_PATH.tmp"
  echo "⚠️  Não foi possível obter a configuração do servidor."
  if [ -f "$CONFIG_PATH" ]; then
    echo "ℹ️ Usando configuração local existente."
  else
    echo "❌ Erro: Nenhuma configuração em '$CONFIG_PATH'."
    exit 1
  fi
fi

read_config() {
  node -e "
    const fs = require('fs');
    const config = JSON.parse(fs.readFileSync('$CONFIG_PATH', 'utf8'));
    console.log(config['$1'] || '');
  "
}

ORG_SLUG=$(read_config "org_slug")
APP_NAME=$(read_config "app_name")
PACKAGE_ID=$(read_config "package_id")
PRIMARY_COLOR=$(read_config "primary_color")
SECONDARY_COLOR=$(read_config "secondary_color")
SERVER_URL=$(read_config "server_url")
if [ -n "$FLOWOS_SERVER_URL" ]; then
  SERVER_URL="$FLOWOS_SERVER_URL"
fi
# Chrome/APK devem falar com o domínio HTTPS, não com o IP:4000 do fetch de config.
if [[ "$SERVER_URL" == *"167.172.136.42"* ]]; then
  SERVER_URL="https://api.fgaos.com.br"
fi
if [[ "$SERVER_URL" == http://api.fgaos.com.br* ]]; then
  SERVER_URL="https://api.fgaos.com.br"
fi
VERSION_NAME=$(read_config "version_name")
VERSION_CODE=$(read_config "version_code")
# Override local (o fetch da API costuma zerar version_* do config do cliente)
if [ -n "${WL_VERSION_NAME:-}" ]; then VERSION_NAME="$WL_VERSION_NAME"; fi
if [ -n "${WL_VERSION_CODE:-}" ]; then VERSION_CODE="$WL_VERSION_CODE"; fi
LOGIN_VIDEO_URL_ORIGINAL=$(read_config "login_video_url")

fix_vps_url() {
  local url="$1"
  if [[ "$url" =~ "167.172.136.42" ]]; then
    if [[ ! "$url" =~ ":4000" ]]; then
      url="${url/167.172.136.42/167.172.136.42:4000}"
    fi
    url="${url/https:\/\//http:\/\/}"
  fi
  echo "$url"
}

LOGIN_VIDEO_URL_FIXED=$(fix_vps_url "$LOGIN_VIDEO_URL_ORIGINAL")

if [ -z "$ORG_SLUG" ]; then ORG_SLUG="$CLIENT_NAME"; fi
if [ -z "$PACKAGE_ID" ]; then PACKAGE_ID="$DEFAULT_PACKAGE_ID"; fi
if [ -z "$PRIMARY_COLOR" ]; then
  case "$WL_ECOSYSTEM" in
    grillflow) PRIMARY_COLOR="FF4500" ;;
    barberflow) PRIMARY_COLOR="00F0FF" ;;
    autoflow) PRIMARY_COLOR="0EA5E9" ;;
    *) PRIMARY_COLOR="00F0FF" ;;
  esac
fi
if [ -z "$SECONDARY_COLOR" ]; then
  case "$WL_ECOSYSTEM" in
    grillflow) SECONDARY_COLOR="FFB300" ;;
    *) SECONDARY_COLOR="0B0C10" ;;
  esac
fi
if [ -z "$APP_NAME" ]; then
  case "$WL_ECOSYSTEM" in
    grillflow) APP_NAME="GrillFlow" ;;
    barberflow) APP_NAME="Agenda OS" ;;
    fitflow) APP_NAME="FitFlow" ;;
    autoflow) APP_NAME="AutoFlow" ;;
    *) APP_NAME="FlowOS" ;;
  esac
fi

LOGO_URL_ORIGINAL=$(read_config "logo_url")
LOGO_URL_FIXED=$(fix_vps_url "$LOGO_URL_ORIGINAL")
LOGO_URL="$LOGO_URL_FIXED"
CLIENT_ICON_PATH="clients/$CLIENT_NAME/icon.png"

if [ -n "$LOGO_URL_ORIGINAL" ]; then
  echo "🎨 Baixando logotipo..."
  curl -k -L -s -f "$LOGO_URL_ORIGINAL" > "$CLIENT_ICON_PATH.tmp"
  DOWNLOAD_SUCCESS=$?
  if [ $DOWNLOAD_SUCCESS -ne 0 ] || [ ! -s "$CLIENT_ICON_PATH.tmp" ]; then
    curl -k -L -s -f "$LOGO_URL_FIXED" > "$CLIENT_ICON_PATH.tmp"
    DOWNLOAD_SUCCESS=$?
  fi
  if [ $DOWNLOAD_SUCCESS -eq 0 ] && [ -s "$CLIENT_ICON_PATH.tmp" ]; then
    mv "$CLIENT_ICON_PATH.tmp" "$CLIENT_ICON_PATH"
    echo "✅ Ícone salvo em $CLIENT_ICON_PATH"
  else
    rm -f "$CLIENT_ICON_PATH.tmp"
  fi
fi

LOGIN_VIDEO_BACKUP="${LOGIN_VIDEO_PATH}.backup"
if [ -n "$LOGIN_VIDEO_URL_ORIGINAL" ]; then
  echo "📹 Baixando vídeo de login..."
  if [ -f "$LOGIN_VIDEO_PATH" ] && [ ! -f "$LOGIN_VIDEO_BACKUP" ]; then
    cp "$LOGIN_VIDEO_PATH" "$LOGIN_VIDEO_BACKUP"
  fi
  mkdir -p "$(dirname "$LOGIN_VIDEO_PATH")"
  curl -k -L -s -f "$LOGIN_VIDEO_URL_ORIGINAL" > "${LOGIN_VIDEO_PATH}.tmp"
  DOWNLOAD_SUCCESS=$?
  if [ $DOWNLOAD_SUCCESS -ne 0 ] || [ ! -s "${LOGIN_VIDEO_PATH}.tmp" ]; then
    curl -k -L -s -f "$LOGIN_VIDEO_URL_FIXED" > "${LOGIN_VIDEO_PATH}.tmp"
    DOWNLOAD_SUCCESS=$?
  fi
  if [ $DOWNLOAD_SUCCESS -eq 0 ] && [ -s "${LOGIN_VIDEO_PATH}.tmp" ]; then
    mv "${LOGIN_VIDEO_PATH}.tmp" "$LOGIN_VIDEO_PATH"
    echo "✅ Vídeo de login atualizado."
  else
    rm -f "${LOGIN_VIDEO_PATH}.tmp"
  fi
fi

echo "=================================================="
echo "🏗️  Build White Label ($WL_ECOSYSTEM)"
echo "👉 Cliente:       $CLIENT_NAME"
echo "👉 Org Slug:      $ORG_SLUG"
echo "👉 App Name:      $APP_NAME"
echo "👉 Package ID:    $PACKAGE_ID"
echo "👉 Primary Color: #$PRIMARY_COLOR"
echo "👉 Server URL:    $SERVER_URL"
echo "👉 Build:         $BUILD_TYPE"
echo "=================================================="

export PACKAGE_ID="$PACKAGE_ID"

IS_WEB_RUN=false
IS_DESKTOP_BUILD=false
[ "$BUILD_TYPE" = "run-web" ] && IS_WEB_RUN=true
if [ "$BUILD_TYPE" = "linux" ] || [ "$BUILD_TYPE" = "windows" ]; then
  IS_DESKTOP_BUILD=true
fi
SKIP_ANDROID_SETUP=false
if [ "$IS_WEB_RUN" = true ] || [ "$IS_DESKTOP_BUILD" = true ]; then
  SKIP_ANDROID_SETUP=true
fi

CLIENT_GOOGLE_SERVICES="clients/$CLIENT_NAME/google-services.json"
DEFAULT_GOOGLE_SERVICES="android/app/google-services.json"
BACKUP_GOOGLE_SERVICES="android/app/google-services.json.backup"
LAUNCHER_YAML_BACKUP="${LAUNCHER_ICONS_YAML}.whitelabel.backup"
HAS_CUSTOM_FIREBASE=false
TEMP_ICON_PATH="assets/whitelabel_icon_temp_${CLIENT_NAME}.png"
HAS_CUSTOM_FLAVOR_RES=false
# YAML isolado: NÃO usar flutter_launcher_icons-*.yaml — o pacote processa
# todos os arquivos desse padrão e regenera ícones dos outros flavors.
WL_LAUNCHER_YAML=".whitelabel_launcher_icons_${CLIENT_NAME}.yaml"
ICON_GEN_LOCK="$(pwd)/.whitelabel_icon_gen.lock"
HAS_DESKTOP_BRANDING=false
DESKTOP_BINARY_NAME="flow_os"
WIN_MAIN_CPP="windows/runner/main.cpp"
WIN_RUNNER_RC="windows/runner/Runner.rc"
WIN_CMAKE="windows/CMakeLists.txt"
LINUX_APP_CC="linux/runner/my_application.cc"
LINUX_CMAKE="linux/CMakeLists.txt"

sanitize_binary_name() {
  local raw="${1:-flow_os}"
  local cleaned
  cleaned=$(printf '%s' "$raw" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9_]/_/g' | sed 's/__*/_/g' | sed 's/^_//;s/_$//')
  if [ -z "$cleaned" ]; then
    echo "flow_os"
  else
    echo "$cleaned"
  fi
}

backup_desktop_file() {
  local file="$1"
  if [ -f "$file" ] && [ ! -f "${file}.whitelabel.backup" ]; then
    cp "$file" "${file}.whitelabel.backup"
  fi
}

restore_desktop_file() {
  local file="$1"
  if [ -f "${file}.whitelabel.backup" ]; then
    mv "${file}.whitelabel.backup" "$file"
  fi
}

apply_desktop_branding() {
  local display_name="$1"
  local binary_name="$2"
  local package_id="$3"

  echo "🖥️  Branding desktop: $display_name ($binary_name.exe)"

  backup_desktop_file "$WIN_MAIN_CPP"
  backup_desktop_file "$WIN_RUNNER_RC"
  backup_desktop_file "$WIN_CMAKE"
  backup_desktop_file "$LINUX_APP_CC"
  backup_desktop_file "$LINUX_CMAKE"
  HAS_DESKTOP_BRANDING=true
  DESKTOP_BINARY_NAME="$binary_name"

  node -e '
    const fs = require("fs");
    const displayName = process.argv[1];
    const binaryName = process.argv[2];
    const packageId = process.argv[3];

    const patch = (file, pairs) => {
      if (!fs.existsSync(file)) return;
      let content = fs.readFileSync(file, "utf8");
      for (const [from, to] of pairs) content = content.split(from).join(to);
      fs.writeFileSync(file, content);
    };

    patch("windows/runner/main.cpp", [
      ["L\"flow_os\"", `L"${displayName.replace(/\\/g, "\\\\").replace(/"/g, "\\\"")}"`],
    ]);

    patch("windows/runner/Runner.rc", [
      ["VALUE \"FileDescription\", \"flow_os\"", `VALUE "FileDescription", "${displayName}"`],
      ["VALUE \"InternalName\", \"flow_os\"", `VALUE "InternalName", "${binaryName}"`],
      ["VALUE \"OriginalFilename\", \"flow_os.exe\"", `VALUE "OriginalFilename", "${binaryName}.exe"`],
      ["VALUE \"ProductName\", \"flow_os\"", `VALUE "ProductName", "${displayName}"`],
    ]);

    patch("windows/CMakeLists.txt", [
      ["project(flow_os LANGUAGES CXX)", `project(${binaryName} LANGUAGES CXX)`],
      ["set(BINARY_NAME \"flow_os\")", `set(BINARY_NAME "${binaryName}")`],
    ]);

    patch("linux/runner/my_application.cc", [
      ["gtk_header_bar_set_title(header_bar, \"flow_os\")", `gtk_header_bar_set_title(header_bar, "${displayName.replace(/\\/g, "\\\\").replace(/"/g, "\\\"")}")`],
      ["gtk_window_set_title(window, \"flow_os\")", `gtk_window_set_title(window, "${displayName.replace(/\\/g, "\\\\").replace(/"/g, "\\\"")}")`],
    ]);

    patch("linux/CMakeLists.txt", [
      ["set(BINARY_NAME \"flow_os\")", `set(BINARY_NAME "${binaryName}")`],
      ["set(APPLICATION_ID \"com.example.flow_os\")", `set(APPLICATION_ID "${packageId}")`],
    ]);
  ' "$display_name" "$binary_name" "$package_id"
}

restore_whitelabel_artifacts() {
  # Sempre tenta restaurar: o lock do Node morre ao sair do script e um
  # trap de outro processo concorrente pode pular o restore se achar o pid ainda "vivo".
  node scripts/filter_assets.js restore 2>/dev/null || true
  FILTER_ASSETS_APPLIED=false

  if [ "$HAS_CUSTOM_FLAVOR_RES" = true ] && [ -d "$FLAVOR_RES_BACKUP" ]; then
    echo "↩️ Restaurando recursos Android do flavor $FLAVOR..."
    rm -rf "$FLAVOR_RES_DIR"
    mv "$FLAVOR_RES_BACKUP" "$FLAVOR_RES_DIR"
    HAS_CUSTOM_FLAVOR_RES=false
  fi

  rm -f "$TEMP_ICON_PATH" "$WL_LAUNCHER_YAML"

  if [ -f "$LAUNCHER_YAML_BACKUP" ]; then
    mv "$LAUNCHER_YAML_BACKUP" "$LAUNCHER_ICONS_YAML"
  fi

  if [ "$HAS_CUSTOM_FIREBASE" = true ]; then
    if [ -f "$BACKUP_GOOGLE_SERVICES" ]; then
      mv "$BACKUP_GOOGLE_SERVICES" "$DEFAULT_GOOGLE_SERVICES"
    else
      rm -f "$DEFAULT_GOOGLE_SERVICES"
    fi
    HAS_CUSTOM_FIREBASE=false
  fi

  if [ -f "$LOGIN_VIDEO_BACKUP" ]; then
    mv "$LOGIN_VIDEO_BACKUP" "$LOGIN_VIDEO_PATH"
  fi

  if [ "$HAS_DESKTOP_BRANDING" = true ]; then
    echo "↩️ Restaurando branding desktop..."
    restore_desktop_file "$WIN_MAIN_CPP"
    restore_desktop_file "$WIN_RUNNER_RC"
    restore_desktop_file "$WIN_CMAKE"
    restore_desktop_file "$LINUX_APP_CC"
    restore_desktop_file "$LINUX_CMAKE"
    HAS_DESKTOP_BRANDING=false
    DESKTOP_BINARY_NAME="flow_os"
  fi
}

ensure_google_services_package() {
  if [ "$SKIP_ANDROID_SETUP" = true ] || [ -z "$PACKAGE_ID" ]; then
    return 0
  fi
  if [ ! -f "$DEFAULT_GOOGLE_SERVICES" ]; then
    # Restaura do HEAD se alguém apagou o arquivo no working tree
    REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
    if git -C "$REPO_ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
      git -C "$REPO_ROOT" checkout HEAD -- "frontend/android/app/google-services.json" 2>/dev/null || true
    fi
  fi
  if [ ! -f "$DEFAULT_GOOGLE_SERVICES" ] && [ -f "$(cd "$(dirname "$0")/.." && pwd)/infra/google-services.json" ]; then
    cp "$(cd "$(dirname "$0")/.." && pwd)/infra/google-services.json" "$DEFAULT_GOOGLE_SERVICES"
    echo "⚠️  google-services.json restaurado de infra/ (registre o package FitFlow abaixo)."
  fi
  if [ ! -f "$DEFAULT_GOOGLE_SERVICES" ]; then
    echo "❌ google-services.json ausente em android/app/."
    echo "   Restaure com: git checkout HEAD -- frontend/android/app/google-services.json"
    exit 1
  fi

  local already
  already=$(node -e '
    const fs = require("fs");
    const gs = JSON.parse(fs.readFileSync(process.argv[1], "utf8"));
    const pkg = process.argv[2];
    const found = (gs.client || []).some((c) => {
      return c && c.client_info && c.client_info.android_client_info
        && c.client_info.android_client_info.package_name === pkg;
    });
    process.stdout.write(found ? "yes" : "no");
  ' "$DEFAULT_GOOGLE_SERVICES" "$PACKAGE_ID")

  if [ "$already" = "yes" ]; then
    return 0
  fi

  echo "🔧 Registrando package '$PACKAGE_ID' no google-services.json..."
  if [ ! -f "$BACKUP_GOOGLE_SERVICES" ]; then
    cp "$DEFAULT_GOOGLE_SERVICES" "$BACKUP_GOOGLE_SERVICES"
  fi
  HAS_CUSTOM_FIREBASE=true

  node -e '
    const fs = require("fs");
    const crypto = require("crypto");
    const gsFile = process.argv[1];
    const packageId = process.argv[2];
    const templatePackage = process.argv[3];
    const gs = JSON.parse(fs.readFileSync(gsFile, "utf8"));
    const clients = gs.client || [];
    const exists = clients.some((c) => {
      return c && c.client_info && c.client_info.android_client_info
        && c.client_info.android_client_info.package_name === packageId;
    });
    if (exists) process.exit(0);
    const template = clients.find((c) => {
      return c && c.client_info && c.client_info.android_client_info
        && c.client_info.android_client_info.package_name === templatePackage;
    }) || clients[0];
    if (!template) {
      console.error("google-services.json sem clientes para clonar");
      process.exit(1);
    }
    const clone = JSON.parse(JSON.stringify(template));
    const existingId = String((clone.client_info && clone.client_info.mobilesdk_app_id) || "1:449867044787:android:0");
    const prefix = existingId.split(":").slice(0, 3).join(":") || "1:449867044787:android";
    const suffix = crypto.createHash("md5").update(packageId).digest("hex").slice(0, 22);
    clone.client_info = clone.client_info || {};
    clone.client_info.mobilesdk_app_id = prefix + ":" + suffix;
    clone.client_info.android_client_info = { package_name: packageId };
    clients.push(clone);
    gs.client = clients;
    fs.writeFileSync(gsFile, JSON.stringify(gs, null, 2) + "\n");
  ' "$DEFAULT_GOOGLE_SERVICES" "$PACKAGE_ID" "$DEFAULT_PACKAGE_ID"
}

trap restore_whitelabel_artifacts EXIT INT TERM

if [ "$IS_WEB_RUN" = true ]; then
  echo "🌐 Modo navegador: pulando configurações Android..."
elif [ "$IS_DESKTOP_BUILD" = true ]; then
  echo "💻 Modo desktop (${BUILD_TYPE}): pulando configurações Android..."
fi

if [ "$SKIP_ANDROID_SETUP" != true ] && [ -f "$CLIENT_GOOGLE_SERVICES" ]; then
  if [ -f "$DEFAULT_GOOGLE_SERVICES" ]; then
    cp "$DEFAULT_GOOGLE_SERVICES" "$BACKUP_GOOGLE_SERVICES"
  fi
  cp "$CLIENT_GOOGLE_SERVICES" "$DEFAULT_GOOGLE_SERVICES"
  HAS_CUSTOM_FIREBASE=true
fi

ensure_google_services_package

if [ "$SKIP_ANDROID_SETUP" != true ] && [ -d "$FLAVOR_RES_DIR" ] && [ ! -d "$FLAVOR_RES_BACKUP" ]; then
  cp -a "$FLAVOR_RES_DIR" "$FLAVOR_RES_BACKUP"
  HAS_CUSTOM_FLAVOR_RES=true
fi

if [ "$SKIP_ANDROID_SETUP" != true ] && [ -n "$APP_NAME" ]; then
  mkdir -p "$(dirname "$CLIENT_STRINGS_PATH")"
  cat <<EOT > "$CLIENT_STRINGS_PATH"
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <string name="app_name">$APP_NAME</string>
</resources>
EOT
fi

if [ "$SKIP_ANDROID_SETUP" != true ] && [ -f "$CLIENT_ICON_PATH" ]; then
  (
    flock -x 9
    echo "🎨 Gerando ícone launcher para '$CLIENT_NAME' (flavor $FLAVOR)..."
    cp "$CLIENT_ICON_PATH" "$TEMP_ICON_PATH"
    # Fundo opaco: floodfill antigo comia preto do logo (ex.: CT Fênix) e gerava
    # launcher transparente no Android. FitFlow flatten em preto da marca.
    if command -v convert >/dev/null 2>&1; then
      case "$WL_ECOSYSTEM" in
        fitflow) _icon_flat_bg=black ;;
        grillflow) _icon_flat_bg=black ;;
        barberflow) _icon_flat_bg='#0A0A0A' ;;
        *) _icon_flat_bg=black ;;
      esac
      convert "$TEMP_ICON_PATH" -background "$_icon_flat_bg" -alpha remove -alpha off \
        "$TEMP_ICON_PATH" 2>/dev/null || true
    fi

    # O pacote só grava em android/app/src/<flavor>/ se o arquivo se chama
    # flutter_launcher_icons-<flavor>.yaml. Esconde os OUTROS flavors para
    # não regenerar logo de outro CT no mesmo build.
    _hide_dir=".whitelabel_launcher_icons_hide_$$"
    mkdir -p "$_hide_dir"
    shopt -s nullglob
    for _f in flutter_launcher_icons-*.yaml; do
      [ "$_f" = "$LAUNCHER_ICONS_YAML" ] && continue
      mv "$_f" "$_hide_dir/"
    done
    shopt -u nullglob

    if [ -f "$LAUNCHER_ICONS_YAML" ] && [ ! -f "$LAUNCHER_YAML_BACKUP" ]; then
      cp "$LAUNCHER_ICONS_YAML" "$LAUNCHER_YAML_BACKUP"
    fi

    if [ "$WL_ECOSYSTEM" = "fitflow" ]; then
      # Sem adaptive: launchers OEM (Samsung) pintam fundo branco em adaptive transparente.
      cat <<EOT > "$LAUNCHER_ICONS_YAML"
flutter_launcher_icons:
  android: "ic_launcher"
  ios: false
  image_path: "$TEMP_ICON_PATH"
  min_sdk_android: 24
  flavor: $FLAVOR
EOT
      rm -rf "android/app/src/$FLAVOR/res/mipmap-anydpi-v26" \
             "android/app/src/$FLAVOR/res/drawable-*/ic_launcher_foreground.png" \
             "android/app/src/$FLAVOR/res/drawable/ic_launcher_background.xml" 2>/dev/null || true
    else
      case "$WL_ECOSYSTEM" in
        grillflow) ICON_BG="#000000" ;;
        barberflow) ICON_BG="#0A0A0A" ;;
        *) ICON_BG="#00000000" ;;
      esac
      cat <<EOT > "$LAUNCHER_ICONS_YAML"
flutter_launcher_icons:
  android: "ic_launcher"
  ios: false
  image_path: "$TEMP_ICON_PATH"
  adaptive_icon_background: "$ICON_BG"
  adaptive_icon_foreground: "$TEMP_ICON_PATH"
  min_sdk_android: 24
  flavor: $FLAVOR
EOT
    fi

    _mipmap_out="android/app/src/$FLAVOR/res/mipmap-xxxhdpi/ic_launcher.png"
    _before_mtime=0
    if [ -f "$_mipmap_out" ]; then
      _before_mtime=$(stat -c %Y "$_mipmap_out" 2>/dev/null || echo 0)
    fi

    flutter pub run flutter_launcher_icons -f "$LAUNCHER_ICONS_YAML"
    _icon_status=$?

    if [ -f "$LAUNCHER_YAML_BACKUP" ]; then
      mv "$LAUNCHER_YAML_BACKUP" "$LAUNCHER_ICONS_YAML"
    else
      rm -f "$LAUNCHER_ICONS_YAML"
    fi

    shopt -s nullglob
    for _f in "$_hide_dir"/*; do
      mv "$_f" .
    done
    shopt -u nullglob
    rmdir "$_hide_dir" 2>/dev/null || rm -rf "$_hide_dir"

    if [ "$_icon_status" -ne 0 ]; then
      echo "❌ Falha ao gerar ícone launcher (exit $_icon_status)"
      exit 1
    fi
    if [ ! -f "$_mipmap_out" ]; then
      echo "❌ Ícone launcher não foi gerado em $_mipmap_out"
      exit 1
    fi
    _after_mtime=$(stat -c %Y "$_mipmap_out" 2>/dev/null || echo 0)
    if [ "$_after_mtime" -le "$_before_mtime" ]; then
      echo "❌ Ícone launcher não foi atualizado em $_mipmap_out (logo de outro CT). Abortando."
      exit 1
    fi
    echo "✅ Ícone launcher atualizado: $_mipmap_out"
  ) 9>"$ICON_GEN_LOCK" || exit 1
fi

if [ "$BUILD_TYPE" = "linux" ] || [ "$BUILD_TYPE" = "windows" ]; then
  DESKTOP_BINARY_NAME=$(sanitize_binary_name "${ORG_SLUG:-$CLIENT_NAME}")
  apply_desktop_branding "$APP_NAME" "$DESKTOP_BINARY_NAME" "$PACKAGE_ID"
fi

# Filtra assets por flavor (FitFlow não leva cardápio/Grill/Barber/etc.)
FILTER_ASSETS_APPLIED=false
if [ "$BUILD_TYPE" = "apk" ] || [ "$BUILD_TYPE" = "appbundle" ] || [ "$BUILD_TYPE" = "run" ] || [ "$BUILD_TYPE" = "run-web" ] || [ "$IS_DESKTOP_BUILD" = true ]; then
  echo "🧹 Filtrando assets para flavor '$FLAVOR'..."
  export ASSET_FILTER_OWNER_PID="$$"
  node scripts/filter_assets.js "$FLAVOR" || exit 1
  FILTER_ASSETS_APPLIED=true
fi

if [ "$BUILD_TYPE" = "apk" ] || [ "$BUILD_TYPE" = "appbundle" ] || [ "$BUILD_TYPE" = "run" ] || [ "$IS_DESKTOP_BUILD" = true ]; then
  flutter clean || exit 1
  flutter pub get || exit 1
fi

# run-web não faz flutter clean (lento), mas precisa de package_config.json
if [ "$BUILD_TYPE" = "run-web" ]; then
  if [ ! -f .dart_tool/package_config.json ]; then
    echo "📦 .dart_tool ausente — rodando flutter pub get..."
  fi
  flutter pub get || exit 1
fi

DART_DEFINES=(
  --dart-define=ORG_SLUG="$ORG_SLUG"
  --dart-define=APP_NAME="$APP_NAME"
  --dart-define=PRIMARY_COLOR="$PRIMARY_COLOR"
  --dart-define=SECONDARY_COLOR="$SECONDARY_COLOR"
  --dart-define=SERVER_URL="$SERVER_URL"
  --dart-define=LOGO_URL="$LOGO_URL"
)

# Velopack: URL de updates por cliente (Windows) — usa pasta do cliente (slug do build), não só org_slug
if [ "$BUILD_TYPE" = "windows" ] && [ "$WL_ECOSYSTEM" = "grillflow" ]; then
  VELOPACK_SLUG=$(printf '%s' "$CLIENT_NAME" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-+|-+$//g')
  VELOPACK_API_BASE="${VELOPACK_API_BASE:-${FLOWOS_SERVER_URL:-${SERVER_URL:-https://api.fgaos.com.br}}}"
  VELOPACK_API_BASE="${VELOPACK_API_BASE%/}"
  VELOPACK_UPDATE_URL="${VELOPACK_UPDATE_URL:-${VELOPACK_API_BASE}/downloads/windows/${VELOPACK_SLUG}/}"
  DART_DEFINES+=(
    --dart-define=VELOPACK_UPDATE_URL="$VELOPACK_UPDATE_URL"
    --dart-define=VELOPACK_API_BASE="$VELOPACK_API_BASE"
  )
  echo "🔄 Velopack update URL: $VELOPACK_UPDATE_URL"
fi

# APK white-label: só arm64 (celulares reais). Override: APK_TARGET_PLATFORM=android-arm,android-arm64
APK_TARGET_PLATFORM="${APK_TARGET_PLATFORM:-android-arm64}"

# Reaplica o filtro imediatamente antes do compilador. Um trap concorrente
# (e o IDE) podem restaurar o pubspec entre o flutter pub get e o build.
if [ "${FILTER_ASSETS_APPLIED:-false}" = true ]; then
  echo "🧹 Reaplicando filtro de assets antes do compilador..."
  export ASSET_FILTER_OWNER_PID="$$"
  node scripts/filter_assets.js "$FLAVOR" || exit 1
fi

if [ "$BUILD_TYPE" = "run-web" ]; then
  flutter run -d chrome -t "$ENTRYPOINT" "${DART_DEFINES[@]}"
  BUILD_EXIT_CODE=$?
elif [ "$BUILD_TYPE" = "run" ]; then
  (cd android && ./gradlew --stop) 2>/dev/null || true
  if command -v adb >/dev/null 2>&1; then
    if adb devices 2>/dev/null | grep -qE '[[:space:]]device$'; then
      adb shell pm clear "$PACKAGE_ID" 2>/dev/null || true
    fi
  fi
  flutter run --flavor "$FLAVOR" -t "$ENTRYPOINT" "${DART_DEFINES[@]}"
  BUILD_EXIT_CODE=$?
elif [ "$BUILD_TYPE" = "linux" ] || [ "$BUILD_TYPE" = "windows" ]; then
  flutter build "$BUILD_TYPE" --release \
    -t "$ENTRYPOINT" \
    --build-name="$VERSION_NAME" \
    --build-number="$VERSION_CODE" \
    "${DART_DEFINES[@]}"
  BUILD_EXIT_CODE=$?
elif [ "$BUILD_TYPE" = "apk" ]; then
  echo "📦 APK target-platform: $APK_TARGET_PLATFORM"
  flutter build apk \
    --flavor "$FLAVOR" \
    -t "$ENTRYPOINT" \
    --release \
    --target-platform="$APK_TARGET_PLATFORM" \
    --build-name="$VERSION_NAME" \
    --build-number="$VERSION_CODE" \
    "${DART_DEFINES[@]}"
  BUILD_EXIT_CODE=$?
else
  flutter build "$BUILD_TYPE" \
    --flavor "$FLAVOR" \
    -t "$ENTRYPOINT" \
    --build-name="$VERSION_NAME" \
    --build-number="$VERSION_CODE" \
    "${DART_DEFINES[@]}"
  BUILD_EXIT_CODE=$?
fi

restore_whitelabel_artifacts
trap - EXIT INT TERM

if [ "${BUILD_EXIT_CODE:-1}" -eq 0 ]; then
  echo "✅ Sucesso!"
  if [ "$BUILD_TYPE" = "apk" ]; then
    echo "📂 APK: build/app/outputs/flutter-apk/app-${FLAVOR}-release.apk"
    SCRIPT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
    ROOT_DIR="${ROOT_DIR:-$SCRIPT_ROOT}"
    export ROOT_DIR
    source "${SCRIPT_ROOT}/scripts/lib/colors.sh" 2>/dev/null || true
    source "${SCRIPT_ROOT}/scripts/lib/config.sh" 2>/dev/null || true
    source "${SCRIPT_ROOT}/scripts/lib/apk_downloads.sh" 2>/dev/null || true
    featured="false"
    [ "$CLIENT_NAME" = "ctjhowntopteam" ] && featured="true"
    publish_apk_outputs "${SCRIPT_ROOT}/frontend/build/app/outputs/flutter-apk" "$CLIENT_NAME" "$APP_NAME" "$WL_ECOSYSTEM" "$VERSION_NAME" "$VERSION_CODE" "$featured" || true
  elif [ "$BUILD_TYPE" = "linux" ]; then
    echo "📂 Linux: build/linux/x64/release/bundle/${DESKTOP_BINARY_NAME}"
  elif [ "$BUILD_TYPE" = "windows" ]; then
    echo "📂 Windows: build/windows/x64/runner/Release/${DESKTOP_BINARY_NAME}.exe"
    echo "🏷️  Nome do app: $APP_NAME"
  fi
else
  printf 'Build falhou com codigo %s.\n' "${BUILD_EXIT_CODE:-1}"
  exit "${BUILD_EXIT_CODE:-1}"
fi
