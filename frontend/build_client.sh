#!/bin/bash
# ==============================================================================
# Script de Compilação White Label - FitFlow
# ==============================================================================
# Este script lê a configuração de um cliente em `clients/<cliente>/config.json`,
# configura os assets temporários (ícones) e dispara o build do Flutter
# injetando os parâmetros via --dart-define.
#
# Uso:
#   ./build_client.sh <nome_do_cliente> [apk|appbundle|run|run-web]
#
# Exemplo:
#   ./build_client.sh fitflow apk
# ==============================================================================

CLIENT_NAME=$1
BUILD_TYPE=${2:-apk} # default para apk se não especificado (ótimo para testes)

if [ -z "$CLIENT_NAME" ]; then
  echo "❌ Erro: Nome do cliente não especificado."
  echo "Uso: $0 <nome_do_cliente> [apk|appbundle]"
  exit 1
fi

CONFIG_PATH="clients/$CLIENT_NAME/config.json"

# Garantir que o diretório do cliente exista
mkdir -p "clients/$CLIENT_NAME"

# Tenta baixar a configuração do backend
API_URL=${FLOWOS_API_URL:-"http://localhost:4000"}
echo "🌐 Tentando obter a configuração dinâmica do servidor ($API_URL)..."
curl -k -L -s -f "$API_URL/api/fitflow/whitelabel/config?slug=$CLIENT_NAME" > "$CONFIG_PATH.tmp"

if [ $? -eq 0 ] && [ -s "$CONFIG_PATH.tmp" ]; then
  mv "$CONFIG_PATH.tmp" "$CONFIG_PATH"
  echo "📥 Configuração baixada com sucesso e salva em: $CONFIG_PATH"
else
  rm -f "$CONFIG_PATH.tmp"
  echo "⚠️  Não foi possível obter a configuração do servidor."
  if [ -f "$CONFIG_PATH" ]; then
    echo "ℹ️ Usando a configuração local existente como fallback."
  else
    echo "❌ Erro: Nenhuma configuração local encontrada em '$CONFIG_PATH' e falha ao baixar do servidor."
    exit 1
  fi
fi

echo "📖 Lendo configuração do cliente '$CLIENT_NAME'..."

# Usar Node.js para parsing robusto de JSON (garantido no ambiente)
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
  echo "🔧 Usando URL do servidor customizada pelo ambiente: $FLOWOS_SERVER_URL"
  SERVER_URL="$FLOWOS_SERVER_URL"
fi
VERSION_NAME=$(read_config "version_name")
VERSION_CODE=$(read_config "version_code")
LOGIN_VIDEO_URL_ORIGINAL=$(read_config "login_video_url")

# Corrige as URLs caso apontem para a VPS sem a porta 4000 e força protocolo HTTP para a porta 4000
fix_vps_url() {
  local url="$1"
  if [[ "$url" =~ "167.172.136.42" ]]; then
    # Se não contiver a porta 4000, insere
    if [[ ! "$url" =~ ":4000" ]]; then
      url="${url/167.172.136.42/167.172.136.42:4000}"
    fi
    # Força usar http:// ao invés de https:// se for a VPS na porta 4000
    url="${url/https:\/\//http:\/\/}"
  fi
  echo "$url"
}

LOGIN_VIDEO_URL_FIXED=$(fix_vps_url "$LOGIN_VIDEO_URL_ORIGINAL")

if [ -z "$ORG_SLUG" ] || [ -z "$PACKAGE_ID" ] || [ -z "$PRIMARY_COLOR" ]; then
  echo "❌ Erro: Parâmetros obrigatórios ausentes no config.json (org_slug, package_id, primary_color)."
  exit 1
fi

# Tentar baixar o logotipo dinamicamente para usar como ícone do app
LOGO_URL_ORIGINAL=$(read_config "logo_url")
LOGO_URL_FIXED=$(fix_vps_url "$LOGO_URL_ORIGINAL")
LOGO_URL="$LOGO_URL_FIXED" # Mantido LOGO_URL para compatibilidade com o --dart-define do Flutter
CLIENT_ICON_PATH="clients/$CLIENT_NAME/icon.png"

if [ -n "$LOGO_URL_ORIGINAL" ]; then
  echo "🎨 Encontrado logo_url na configuração. Baixando logotipo para o ícone..."
  # Tenta primeiro a URL original pública (porta 80/443)
  curl -k -L -s -f "$LOGO_URL_ORIGINAL" > "$CLIENT_ICON_PATH.tmp"
  DOWNLOAD_SUCCESS=$?
  
  # Se falhar, tenta a URL corrigida (porta 4000 com HTTP)
  if [ $DOWNLOAD_SUCCESS -ne 0 ] || [ ! -s "$CLIENT_ICON_PATH.tmp" ]; then
    echo "🔄 Tentando download do logotipo com URL alternativa..."
    curl -k -L -s -f "$LOGO_URL_FIXED" > "$CLIENT_ICON_PATH.tmp"
    DOWNLOAD_SUCCESS=$?
  fi

  if [ $DOWNLOAD_SUCCESS -eq 0 ] && [ -s "$CLIENT_ICON_PATH.tmp" ]; then
    mv "$CLIENT_ICON_PATH.tmp" "$CLIENT_ICON_PATH"
    echo "✅ Ícone baixado e atualizado com sucesso em $CLIENT_ICON_PATH"
  else
    rm -f "$CLIENT_ICON_PATH.tmp"
    echo "⚠️  Falha ao baixar logotipo da URL. Mantendo o ícone local existente se disponível."
  fi
fi

# Tentar baixar o vídeo de login customizado
LOGIN_VIDEO_PATH="assets/images/video_login.mp4"
LOGIN_VIDEO_BACKUP="assets/images/video_login.mp4.backup"
HAS_CUSTOM_VIDEO=false

if [ -n "$LOGIN_VIDEO_URL_ORIGINAL" ]; then
  echo "📹 Encontrado login_video_url na configuração. Baixando vídeo customizado..."
  if [ -f "$LOGIN_VIDEO_PATH" ] && [ ! -f "$LOGIN_VIDEO_BACKUP" ]; then
    echo "💾 Criando backup do vídeo de login padrão..."
    cp "$LOGIN_VIDEO_PATH" "$LOGIN_VIDEO_BACKUP"
  fi
  # Cria a pasta de destino caso não exista
  mkdir -p "$(dirname "$LOGIN_VIDEO_PATH")"
  
  # Tenta primeiro a URL original pública (porta 80/443)
  curl -k -L -s -f "$LOGIN_VIDEO_URL_ORIGINAL" > "$LOGIN_VIDEO_PATH.tmp"
  DOWNLOAD_SUCCESS=$?
  
  # Se falhar, tenta a URL corrigida (porta 4000 com HTTP)
  if [ $DOWNLOAD_SUCCESS -ne 0 ] || [ ! -s "$LOGIN_VIDEO_PATH.tmp" ]; then
    echo "🔄 Tentando download do vídeo com URL alternativa..."
    curl -k -L -s -f "$LOGIN_VIDEO_URL_FIXED" > "$LOGIN_VIDEO_PATH.tmp"
    DOWNLOAD_SUCCESS=$?
  fi

  if [ $DOWNLOAD_SUCCESS -eq 0 ] && [ -s "$LOGIN_VIDEO_PATH.tmp" ]; then
    mv "$LOGIN_VIDEO_PATH.tmp" "$LOGIN_VIDEO_PATH"
    HAS_CUSTOM_VIDEO=true
    echo "✅ Vídeo de login baixado e substituído com sucesso!"
  else
    rm -f "$LOGIN_VIDEO_PATH.tmp"
    echo "⚠️  Falha ao baixar vídeo do login. Mantendo o vídeo de login padrão."
  fi
fi

echo "=================================================="
echo "🏗️  Iniciando build White Label:"
echo "👉 Cliente:       $CLIENT_NAME"
echo "👉 Org Slug:      $ORG_SLUG"
echo "👉 App Name:      $APP_NAME"
echo "👉 Package ID:    $PACKAGE_ID"
echo "👉 Primary Color: #$PRIMARY_COLOR"
echo "👉 Server URL:    $SERVER_URL"
echo "👉 Tipo de Build: $BUILD_TYPE"
echo "=================================================="

# Exportar a variável de ambiente para ser lida pelo Gradle (build.gradle.kts)
export PACKAGE_ID="$PACKAGE_ID"

IS_WEB_RUN=false
if [ "$BUILD_TYPE" = "run-web" ]; then
  IS_WEB_RUN=true
fi

# ── Gerenciamento do Firebase (google-services.json) ────────────
CLIENT_GOOGLE_SERVICES="clients/$CLIENT_NAME/google-services.json"
DEFAULT_GOOGLE_SERVICES="android/app/google-services.json"
BACKUP_GOOGLE_SERVICES="android/app/google-services.json.backup"

HAS_CUSTOM_FIREBASE=false

if [ "$IS_WEB_RUN" = true ]; then
  echo "🌐 Modo navegador: pulando configurações Android (Firebase, ícones, strings.xml)..."
fi

if [ "$IS_WEB_RUN" != true ] && [ -f "$CLIENT_GOOGLE_SERVICES" ]; then
  echo "🔥 Encontrado google-services.json customizado para o cliente."
  if [ -f "$DEFAULT_GOOGLE_SERVICES" ]; then
    echo "💾 Criando backup do google-services.json padrão..."
    cp "$DEFAULT_GOOGLE_SERVICES" "$BACKUP_GOOGLE_SERVICES"
  fi
  echo "📥 Copiando google-services.json do cliente..."
  cp "$CLIENT_GOOGLE_SERVICES" "$DEFAULT_GOOGLE_SERVICES"
  HAS_CUSTOM_FIREBASE=true
elif [ "$IS_WEB_RUN" != true ]; then
  echo "⚠️  Nenhum google-services.json encontrado em '$CLIENT_GOOGLE_SERVICES'."
  echo "   O build usará o arquivo padrão do repositório. O package_id '$PACKAGE_ID' deve estar cadastrado nele."
fi

# ── Gerenciamento de recursos Android do flavor fitflow ─────────
CLIENT_STRINGS_PATH="android/app/src/fitflow/res/values/strings.xml"
FITFLOW_RES_DIR="android/app/src/fitflow/res"
FITFLOW_RES_BACKUP="android/app/src/fitflow/res.whitelabel.backup"
TEMP_ICON_PATH="assets/whitelabel_icon_temp.png"
HAS_CUSTOM_FITFLOW_RES=false

restore_whitelabel_artifacts() {
  if [ "$HAS_CUSTOM_FITFLOW_RES" = true ] && [ -d "$FITFLOW_RES_BACKUP" ]; then
    echo "↩️ Restaurando recursos Android originais do flavor fitflow..."
    rm -rf "$FITFLOW_RES_DIR"
    mv "$FITFLOW_RES_BACKUP" "$FITFLOW_RES_DIR"
    HAS_CUSTOM_FITFLOW_RES=false
  fi

  if [ -f "$TEMP_ICON_PATH" ]; then
    rm -f "$TEMP_ICON_PATH"
  fi

  if [ "$HAS_CUSTOM_FIREBASE" = true ]; then
    if [ -f "$BACKUP_GOOGLE_SERVICES" ]; then
      echo "↩️ Restaurando google-services.json padrão..."
      mv "$BACKUP_GOOGLE_SERVICES" "$DEFAULT_GOOGLE_SERVICES"
    else
      echo "🗑️ Removendo google-services.json customizado..."
      rm -f "$DEFAULT_GOOGLE_SERVICES"
    fi
    HAS_CUSTOM_FIREBASE=false
  fi

  if [ -f "$LOGIN_VIDEO_BACKUP" ]; then
    echo "↩️ Restaurando vídeo de login padrão..."
    mv "$LOGIN_VIDEO_BACKUP" "$LOGIN_VIDEO_PATH"
  fi
}

trap restore_whitelabel_artifacts EXIT INT TERM

if [ "$IS_WEB_RUN" != true ] && [ -d "$FITFLOW_RES_DIR" ] && [ ! -d "$FITFLOW_RES_BACKUP" ]; then
  echo "💾 Criando backup dos recursos Android do flavor fitflow..."
  cp -a "$FITFLOW_RES_DIR" "$FITFLOW_RES_BACKUP"
  HAS_CUSTOM_FITFLOW_RES=true
fi

if [ "$IS_WEB_RUN" != true ] && [ -n "$APP_NAME" ]; then
  echo "📝 Configurando o nome do aplicativo para '$APP_NAME'..."
  mkdir -p "$(dirname "$CLIENT_STRINGS_PATH")"
  
  # Grava o strings.xml com o nome dinâmico da organização
  cat <<EOT > "$CLIENT_STRINGS_PATH"
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <string name="app_name">$APP_NAME</string>
</resources>
EOT
fi

# ── Gerenciamento do Ícone do App ───────────────────────────────
CLIENT_ICON_PATH="clients/$CLIENT_NAME/icon.png"

if [ "$IS_WEB_RUN" != true ] && [ -f "$CLIENT_ICON_PATH" ]; then
  echo "🎨 Copiando ícone customizado do cliente..."
  cp "$CLIENT_ICON_PATH" "$TEMP_ICON_PATH"
  
  # Cria o arquivo de configuração temporário para flutter_launcher_icons
  # O adaptive_icon_background agora usa a cor primária dinâmica da organização
  cat <<EOT > flutter_launcher_icons-fitflow.yaml
flutter_launcher_icons:
  android: "ic_launcher"
  ios: true
  image_path: "$TEMP_ICON_PATH"
  adaptive_icon_background: "#$PRIMARY_COLOR"
  adaptive_icon_foreground: "$TEMP_ICON_PATH"
  min_sdk_android: 24
  flavor: fitflow
EOT

  echo "⚙️  Executando flutter_launcher_icons para atualizar recursos visuais..."
  flutter pub run flutter_launcher_icons -f flutter_launcher_icons-fitflow.yaml
  
  # Limpa o arquivo temporário de config
  rm flutter_launcher_icons-fitflow.yaml
elif [ "$IS_WEB_RUN" != true ]; then
  echo "⚠️  Ícone em '$CLIENT_ICON_PATH' não encontrado. Mantendo ícones padrão."
fi

# ── Executando Build ou Emulação do Flutter ─────────────────────
if [ "$BUILD_TYPE" = "apk" ] || [ "$BUILD_TYPE" = "appbundle" ] || [ "$BUILD_TYPE" = "run" ]; then
  echo "🧹 Limpando cache do Flutter (flutter clean)..."
  flutter clean || exit 1
  echo "📦 Restaurando dependências (flutter pub get)..."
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
  echo "🌐 Iniciando emulação no navegador (flutter run -d chrome) com --dart-define..."
  flutter run \
    -d chrome \
    -t lib/main_fitflow.dart \
    "${DART_DEFINES[@]}"
  BUILD_EXIT_CODE=$?
elif [ "$BUILD_TYPE" = "run" ]; then
  echo "🛑 Parando Gradle daemon para reler PACKAGE_ID..."
  (cd android && ./gradlew --stop) 2>/dev/null || true

  if command -v adb >/dev/null 2>&1; then
    if adb devices 2>/dev/null | grep -qE '[[:space:]]device$'; then
      echo "🧼 Limpando dados do app no dispositivo ($PACKAGE_ID)..."
      adb shell pm clear "$PACKAGE_ID" 2>/dev/null || true
    fi
  fi

  echo "📱 Iniciando emulação (flutter run) com --dart-define..."
  flutter run \
    --flavor fitflow \
    -t lib/main_fitflow.dart \
    "${DART_DEFINES[@]}"
  BUILD_EXIT_CODE=$?
else
  echo "🚀 Compilando o aplicativo com --dart-define..."
  flutter build $BUILD_TYPE \
    --flavor fitflow \
    -t lib/main_fitflow.dart \
    --build-name="$VERSION_NAME" \
    --build-number="$VERSION_CODE" \
    "${DART_DEFINES[@]}"
  BUILD_EXIT_CODE=$?
fi

echo "🧹 Limpando arquivos temporários..."
restore_whitelabel_artifacts
trap - EXIT INT TERM

if [ $BUILD_EXIT_CODE -eq 0 ]; then
  echo "✅ Sucesso!"
  if [ "$BUILD_TYPE" = "apk" ]; then
    echo "📂 APK gerado em: build/app/outputs/flutter-apk/app-fitflow-release.apk"
    SCRIPT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
    ROOT_DIR="$SCRIPT_ROOT"
    # shellcheck source=/dev/null
    source "${SCRIPT_ROOT}/scripts/lib/colors.sh"
    # shellcheck source=/dev/null
    source "${SCRIPT_ROOT}/scripts/lib/apk_downloads.sh"
    featured="false"
    [ "$CLIENT_NAME" = "ctjhowntopteam" ] && featured="true"
    publish_apk_outputs "${SCRIPT_ROOT}/frontend/build/app/outputs/flutter-apk" "$CLIENT_NAME" "$APP_NAME" "fitflow" "$VERSION_NAME" "$VERSION_CODE" "$featured" || true
  elif [ "$BUILD_TYPE" = "run" ] || [ "$BUILD_TYPE" = "run-web" ]; then
    echo "✅ Emulação concluída com sucesso."
  else
    echo "📂 AppBundle gerado em: build/app/outputs/bundle/fitflowRelease/app-fitflow-release.aab"
  fi
else
  echo "❌ Erro: A execução ou compilação falhou com código de saída $BUILD_EXIT_CODE."
  exit $BUILD_EXIT_CODE
fi
