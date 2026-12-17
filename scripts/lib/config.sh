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
  [alinhamento]="lib/main_alinhamento.dart"
)

declare -A APP_FLAVOR=(
  [barber]="barberflow"
  [tracker]="tracker"
  [grillflow]="grillflow"
  [admin]="admin"
  [fitflow]="fitflow"
  [alinhamento]="alinhamento"
)

declare -A APP_NAME=(
  [barber]="Agenda OS"
  [tracker]="SentinelaGPS"
  [grillflow]="GrillFlow"
  [admin]="FGA_Group"
  [fitflow]="FitFlow"
  [alinhamento]="Triforce"
)

declare -A APP_VERCEL_PROJECT=(
  [barber]="barberflow"
  [tracker]="sentinelagps"
  [grillflow]="grillflow"
  [admin]="fgaos"
  [fitflow]="fitflow"
  [alinhamento]="triforce"
)

declare -A APP_VERCEL_FOLDER=(
  [barber]="infra/vercel/barberflow"
  [tracker]="infra/vercel/tracker"
  [grillflow]="infra/vercel/grillflow"
  [admin]="infra/vercel/admin"
  [fitflow]="infra/vercel/fitflow"
  [alinhamento]="infra/vercel/alinhamento"
)

declare -A APP_WEB_TITLE=(
  [grillflow]="GrillFlow"
  [barber]="Agenda OS"
  [tracker]="Sentinela GPS"
  [admin]="FGA OS Admin"
  [fitflow]="FitFlow"
  [alinhamento]="Triforce"
)

declare -A APP_WEB_ICON=(
  [grillflow]="assets/logos/grillflow/grillflow.png"
  [barber]="assets/logos/agendaos/logo-agendaos.png"
  [tracker]="assets/logos/sentinelagps/icon_tracker_final.png"
  [admin]="assets/logos/FGA OS/triforce-pwa-icon.png"
  [fitflow]="assets/images/logo-atualizada.png"
  [alinhamento]="assets/logos/FGA OS/triforce-pwa-icon.png"
)

# Flags extras para flutter build web (ex.: --no-wasm-dry-run economiza ~30-60s)
FLUTTER_WEB_BUILD_FLAGS="${FLUTTER_WEB_BUILD_FLAGS:---no-wasm-dry-run}"

VERCEL_ORG_ID="${VERCEL_ORG_ID:-team_SZO3A6xJmtO9q2QCTS1KNODa}"

# IDs dos projetos Vercel (mesmos dos workflows .github/workflows/deploy-*-vercel.yml)
declare -A APP_VERCEL_PROJECT_ID=(
  [barber]="prj_bZVWudIfyAUSvKiUcZa6sjMjS39e"
  [tracker]="prj_lLl9AWWBlIgw6Jvtt0wQHS22Mlcw"
  [grillflow]="prj_7sPCDLZIhAgWcssIyrE5hWLRGGJY"
  [admin]="prj_oT8kX32jRoTnNtsApAvMa1M0SFmi"
  [fitflow]="prj_2x82NYXQ31mrbPjfkvp1PIrABLBM"
  [alinhamento]="${TRIFORCE_VERCEL_PROJECT_ID:-prj_mi2KJgfiAcuhmnWMVcqQAM9lb8vg}"
)

declare -A APP_VERCEL_URL=(
  [barber]="https://barberflow.vercel.app"
  [tracker]="https://sentinelagps.vercel.app"
  [grillflow]="https://grillflow.vercel.app"
  [admin]="https://fgaos.vercel.app"
  [fitflow]="https://fitflow-mu-ten.vercel.app"
  [alinhamento]="https://triforce.vercel.app"
)

FITFLOW_VERCEL_PROJECT_ID="${FITFLOW_VERCEL_PROJECT_ID:-${APP_VERCEL_PROJECT_ID[fitflow]}}"
FITFLOW_VERCEL_ORG_ID="${FITFLOW_VERCEL_ORG_ID:-$VERCEL_ORG_ID}"

ADMIN_VERCEL_PROJECT_ID="${ADMIN_VERCEL_PROJECT_ID:-${APP_VERCEL_PROJECT_ID[admin]}}"
ADMIN_VERCEL_ORG_ID="${ADMIN_VERCEL_ORG_ID:-$VERCEL_ORG_ID}"
ADMIN_VERCEL_URL="${ADMIN_VERCEL_URL:-${APP_VERCEL_URL[admin]}}"

PAGINA_VERCEL_PROJECT_ID="${PAGINA_VERCEL_PROJECT_ID:-prj_F5Gs2PTbccXrg4HYRs6P021izmed}"
PAGINA_VERCEL_URL="${PAGINA_VERCEL_URL:-https://www.openitapipoca.com.br}"

# Ordem do deploy completo (Flutter → Vercel)
DEPLOY_ALL_FLUTTER_MODULES=(admin fitflow barber tracker grillflow alinhamento)
