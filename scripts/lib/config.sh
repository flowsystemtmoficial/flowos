#!/bin/bash

FGAOS_STATE_DIR="${HOME}/.config/fgaos"
FGAOS_STATE_FILE="${FGAOS_STATE_DIR}/last.json"

VPS_API_URL="${VPS_API_URL:-https://api.fgaos.com.br}"
VPS_API_URL_LEGACY="${VPS_API_URL_LEGACY:-http://167.172.136.42:4000}"
LOCAL_API_URL="${LOCAL_API_URL:-http://localhost:4000}"

declare -A APP_ENTRYPOINT=(
  [barber]="lib/main_barber.dart"
  [tracker]="lib/main_tracker.dart"
  [grillflow]="lib/main_grillflow.dart"
  [admin]="lib/main_admin.dart"
  [fitflow]="lib/main_fitflow.dart"
)

declare -A APP_FLAVOR=(
  [barber]="barberflow"
  [tracker]="tracker"
  [grillflow]="grillflow"
  [admin]="admin"
  [fitflow]="fitflow"
)

declare -A APP_NAME=(
  [barber]="Agenda OS"
  [tracker]="SentinelaGPS"
  [grillflow]="GrillFlow"
  [admin]="FGA_Group"
  [fitflow]="FitFlow"
)

declare -A APP_VERCEL_PROJECT=(
  [barber]="barberflow"
  [tracker]="sentinelagps"
  [grillflow]="grillflow"
  [admin]="flowos-admin"
  [fitflow]="fitflow"
)

declare -A APP_VERCEL_FOLDER=(
  [barber]=".vercel_barberflow"
  [tracker]=".vercel_tracker"
  [grillflow]=".vercel_grillflow"
  [admin]=".vercel_admin"
  [fitflow]=".vercel_fitflow"
)

declare -A APP_WEB_TITLE=(
  [grillflow]="GrillFlow"
  [barber]="Agenda OS"
  [tracker]="Sentinela GPS"
  [admin]="FGA OS Admin"
  [fitflow]="FitFlow"
)

declare -A APP_WEB_ICON=(
  [grillflow]="assets/logos/grillflow/grillflow.png"
  [barber]="assets/logos/agendaos/logo-agendaos.png"
  [tracker]="assets/logos/sentinelagps/icon_tracker_final.png"
  [admin]="assets/logos/FGA OS/Logo_slogan.png"
  [fitflow]="assets/images/logo-atualizada.png"
)

# Flags extras para flutter build web (ex.: --no-wasm-dry-run economiza ~30-60s)
FLUTTER_WEB_BUILD_FLAGS="${FLUTTER_WEB_BUILD_FLAGS:---no-wasm-dry-run}"

FITFLOW_VERCEL_PROJECT_ID="${FITFLOW_VERCEL_PROJECT_ID:-prj_2x82NYXQ31mrbPjfkvp1PIrABLBM}"
FITFLOW_VERCEL_ORG_ID="${FITFLOW_VERCEL_ORG_ID:-team_SZO3A6xJmtO9q2QCTS1KNODa}"
