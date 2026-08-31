#!/bin/bash
# ==============================================================================
# Script de Compilação White Label - FitFlow / GrillFlow / BarberFlow
# ==============================================================================
# Uso:
#   ./build_client.sh <nome_do_cliente> [apk|appbundle|run|run-web|linux|windows] [--ecosystem fitflow|grillflow|barberflow]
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
    fitflow|grillflow|barberflow)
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
  echo "Uso: $0 <nome_do_cliente> [apk|appbundle|run|run-web|linux|windows] [--ecosystem fitflow|grillflow|barberflow]"
  exit 1
fi

case "$BUILD_TYPE" in
  apk|appbundle|run|run-web|linux|windows) ;;
  *)
    echo "❌ Tipo de build inválido: $BUILD_TYPE"
    echo "Uso: $0 <nome_do_cliente> [apk|appbundle|run|run-web|linux|windows] [--ecosystem fitflow|grillflow|barberflow]"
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
  *)
    echo "❌ Ecossistema inválido: $WL_ECOSYSTEM (use fitflow, grillflow ou barberflow)"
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
VERSION_NAME=$(read_config "version_name")
VERSION_CODE=$(read_config "version_code")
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
    *) PRIMARY_COLOR="00F0FF" ;;
  esac
fi
if [ -z "$SECONDARY_COLOR" ]; then
  case "$WL_ECOSYSTEM" in
    grillflow) SECONDARY_COLOR="FFB300" ;;
    *) SECONDARY_COLOR="0B0C10" ;;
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
TEMP_ICON_PATH="assets/whitelabel_icon_temp.png"
HAS_CUSTOM_FLAVOR_RES=false

restore_whitelabel_artifacts() {
  if [ "$HAS_CUSTOM_FLAVOR_RES" = true ] && [ -d "$FLAVOR_RES_BACKUP" ]; then
    echo "↩️ Restaurando recursos Android do flavor $FLAVOR..."
    rm -rf "$FLAVOR_RES_DIR"
    mv "$FLAVOR_RES_BACKUP" "$FLAVOR_RES_DIR"
    HAS_CUSTOM_FLAVOR_RES=false
  fi

  rm -f "$TEMP_ICON_PATH"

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
}

ensure_google_services_package() {
  if [ "$SKIP_ANDROID_SETUP" = true ] || [ -z "$PACKAGE_ID" ]; then
    return 0
  fi
  if [ ! -f "$DEFAULT_GOOGLE_SERVICES" ]; then
    echo "⚠️  google-services.json ausente; o build Android pode falhar."
    return 0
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
  cp "$CLIENT_ICON_PATH" "$TEMP_ICON_PATH"
  if [ -f "$LAUNCHER_ICONS_YAML" ] && [ ! -f "$LAUNCHER_YAML_BACKUP" ]; then
    cp "$LAUNCHER_ICONS_YAML" "$LAUNCHER_YAML_BACKUP"
  fi
  if [ "$WL_ECOSYSTEM" = "fitflow" ]; then
    cat <<EOT > "$LAUNCHER_ICONS_YAML"
flutter_launcher_icons:
  android: "ic_launcher"
  ios: false
  image_path: "$TEMP_ICON_PATH"
  min_sdk_android: 24
  flavor: $FLAVOR
EOT
  else
    case "$WL_ECOSYSTEM" in
      grillflow) ICON_BG="#$PRIMARY_COLOR" ;;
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
  flutter pub run flutter_launcher_icons -f "$LAUNCHER_ICONS_YAML"
  if [ -f "$LAUNCHER_YAML_BACKUP" ]; then
    mv "$LAUNCHER_YAML_BACKUP" "$LAUNCHER_ICONS_YAML"
  else
    rm -f "$LAUNCHER_ICONS_YAML"
  fi
  if [ "$WL_ECOSYSTEM" = "fitflow" ]; then
    rm -rf "$FLAVOR_RES_DIR/mipmap-anydpi-v26"
  fi
fi

if [ "$BUILD_TYPE" = "apk" ] || [ "$BUILD_TYPE" = "appbundle" ] || [ "$BUILD_TYPE" = "run" ] || [ "$IS_DESKTOP_BUILD" = true ]; then
  flutter clean || exit 1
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
    source "${SCRIPT_ROOT}/scripts/lib/colors.sh" 2>/dev/null || true
    source "${SCRIPT_ROOT}/scripts/lib/apk_downloads.sh" 2>/dev/null || true
    featured="false"
    [ "$CLIENT_NAME" = "ctjhowntopteam" ] && featured="true"
    publish_apk_outputs "${SCRIPT_ROOT}/frontend/build/app/outputs/flutter-apk" "$CLIENT_NAME" "$APP_NAME" "$WL_ECOSYSTEM" "$VERSION_NAME" "$VERSION_CODE" "$featured" 2>/dev/null || true
  elif [ "$BUILD_TYPE" = "linux" ]; then
    echo "📂 Linux: build/linux/x64/release/bundle/flow_os"
  elif [ "$BUILD_TYPE" = "windows" ]; then
    echo "📂 Windows: build/windows/x64/runner/Release/flow_os.exe"
  fi
else
  printf 'Build falhou com codigo %s.\n' "${BUILD_EXIT_CODE:-1}"
  exit "${BUILD_EXIT_CODE:-1}"
fi
