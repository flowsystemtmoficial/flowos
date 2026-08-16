#!/bin/bash
# Script de build para a Vercel do Flutter Web

# Pega o arquivo de entrypoint como argumento, default para lib/main_admin.dart
ENTRYPOINT=${1:-lib/main_admin.dart}

echo "=== Iniciando deploy na Vercel com entrypoint: $ENTRYPOINT ==="

# Define pasta do Flutter local na máquina da Vercel
FLUTTER_DIR="$HOME/flutter"

if [ ! -d "$FLUTTER_DIR" ]; then
  echo "Instalando Flutter SDK..."
  git clone https://github.com/flutter/flutter.git --depth 1 -b stable "$FLUTTER_DIR"
fi

# Adiciona Flutter ao PATH
export PATH="$PATH:$FLUTTER_DIR/bin"

echo "Versão do Flutter instalada:"
flutter --version

# Instala dependências do projeto
echo "Buscando dependências..."
flutter pub get

# Atualiza as tags HTML baseado no app alvo
APP_TITLE="FlowOS"
APP_ICON=""

if [[ "$ENTRYPOINT" == *"main_grillflow"* ]]; then
  APP_TITLE="GrillFlow"
  APP_ICON="assets/logos/grillflow/grillflow.png"
elif [[ "$ENTRYPOINT" == *"main_barber"* ]]; then
  APP_TITLE="Agenda OS"
  APP_ICON="assets/logos/barbeflow/barberflow.png"
elif [[ "$ENTRYPOINT" == *"main_tracker"* ]]; then
  APP_TITLE="Sentinela GPS"
  APP_ICON="assets/logos/sentinelagps/icon_tracker_final.png"
elif [[ "$ENTRYPOINT" == *"main_admin"* ]]; then
  APP_TITLE="FGA OS Admin"
  APP_ICON="assets/logos/FGA OS/Logo_slogan.png"
fi

echo "Definindo titulo do site para: $APP_TITLE"
sed -i "s/<title>flow_os<\/title>/<title>$APP_TITLE<\/title>/g" web/index.html
sed -i "s/content=\"flow_os\"/content=\"$APP_TITLE\"/g" web/index.html

# Atualiza também o manifest.json com o nome correto
if [ -f "web/manifest.json" ]; then
  echo "Atualizando manifest.json para o app: $APP_TITLE"
  sed -i "s/\"name\": \"flow_os\"/\"name\": \"$APP_TITLE\"/g" web/manifest.json
  sed -i "s/\"short_name\": \"flow_os\"/\"short_name\": \"$APP_TITLE\"/g" web/manifest.json
fi

if [ -n "$APP_ICON" ] && [ -f "$APP_ICON" ]; then
  echo "Definindo favicon dinâmico de $APP_ICON"
  cp "$APP_ICON" "web/favicon.png"
  
  # Copia também para os ícones do manifesto (PWA)
  mkdir -p web/icons
  cp "$APP_ICON" "web/icons/Icon-192.png"
  cp "$APP_ICON" "web/icons/Icon-512.png"
  cp "$APP_ICON" "web/icons/Icon-maskable-192.png"
  cp "$APP_ICON" "web/icons/Icon-maskable-512.png"
fi

# Roda a compilação web
echo "Compilando para Web..."
flutter build web -t "$ENTRYPOINT" --web-renderer html --release

echo "Build concluída com sucesso!"
