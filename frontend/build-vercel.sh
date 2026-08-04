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

# Roda a compilação web
echo "Compilando para Web..."
flutter build web -t "$ENTRYPOINT" --web-renderer html --release

echo "Build concluída com sucesso!"
