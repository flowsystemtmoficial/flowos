#!/usr/bin/env bash
# GrillFlow C# — launcher white-label (Git Bash / WSL)
# Uso:
#   ./run.sh                      # menu + restaurante + run
#   ./run.sh bragas               # slug direto
#   ./run.sh publish bragas       # publish Release
#   ./run.sh last                 # último slug

set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_PROJECT="$ROOT/src/GrillFlow.App/GrillFlow.App.csproj"
APP_SETTINGS="$ROOT/src/GrillFlow.App/appsettings.json"
APP_SETTINGS_TEMPLATE="$ROOT/src/GrillFlow.App/appsettings.template.json"
STATE_FILE="$ROOT/.grillflow-csharp-state.json"
API_URL="${FLOWOS_API_URL:-https://api.fgaos.com.br}"
API_URL="${API_URL%/}"

CYAN='\033[0;36m'; GREEN='\033[0;32m'; YELLOW='\033[0;33m'; RED='\033[0;31m'; NC='\033[0m'

find_dotnet() {
  if command -v dotnet >/dev/null 2>&1; then
    command -v dotnet
    return
  fi
  local local_dotnet="${LOCALAPPDATA:-$HOME/AppData/Local}/Microsoft/dotnet/dotnet.exe"
  if [[ -x "$local_dotnet" ]]; then
    echo "$local_dotnet"
    return
  fi
  echo -e "${RED}dotnet não encontrado.${NC}" >&2
  exit 1
}

load_state_slug() {
  if [[ -f "$STATE_FILE" ]]; then
    sed -n 's/.*"grill_wl_slug"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$STATE_FILE" | head -n1
  fi
}

save_state_slug() {
  printf '{\n  "grill_wl_slug": "%s"\n}\n' "$1" > "$STATE_FILE"
}

validate_slug() {
  local slug="$1"
  local code
  code=$(curl -sk -o /dev/null -w "%{http_code}" "${API_URL}/api/grillflow/whitelabel/config?slug=${slug}")
  [[ "$code" == "200" ]]
}

set_appsettings() {
  local slug="$1"
  # appsettings.json não é versionado: nasce do template na primeira execução.
  [[ -f "$APP_SETTINGS" ]] || cp "$APP_SETTINGS_TEMPLATE" "$APP_SETTINGS"
  python - "$APP_SETTINGS" "$slug" "$API_URL" <<'PY'
import json, sys
path, slug, api = sys.argv[1], sys.argv[2], sys.argv[3]
with open(path, encoding="utf-8") as f:
    data = json.load(f)
data.setdefault("Api", {})
data["Api"]["OrgSlug"] = slug
data["Api"]["BaseUrl"] = api
data["Api"]["Flavor"] = "grillflow"
data.setdefault("Offline", {})
data["Offline"]["DatabasePath"] = f"grillflow-{slug}.db"
with open(path, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2, ensure_ascii=False)
    f.write("\n")
PY
  echo -e "${GREEN}Configurado OrgSlug='${slug}' em appsettings.json${NC}"
}

fetch_orgs() {
  echo -e "${CYAN}Carregando restaurantes GrillFlow em ${API_URL} ...${NC}"
  curl -sk "${API_URL}/api/grillflow/organizations" \
    | python -c 'import sys,json
d=json.load(sys.stdin)
for o in d.get("organizations",[]):
    print(f"{o.get(\"slug\",\"\")}|{o.get(\"name\",\"\")}")' 2>/dev/null || true
}

select_org() {
  local preferred="${1:-}"
  if [[ -n "$preferred" ]]; then
    if validate_slug "$preferred"; then
      save_state_slug "$preferred"
      echo "$preferred"
      return
    fi
    echo -e "${RED}Slug inválido: ${preferred}${NC}" >&2
    exit 1
  fi

  local org_list filter="" last
  org_list=$(fetch_orgs)
  last=$(load_state_slug || true)

  while true; do
    local slugs=() names=() count=0
    while IFS='|' read -r slug name; do
      [[ -z "$slug" ]] && continue
      if [[ -n "$filter" ]] && ! echo "${slug} ${name}" | grep -qi "$filter"; then
        continue
      fi
      slugs+=("$slug"); names+=("$name"); count=$((count+1))
    done <<< "$org_list"

    echo ""
    echo -e "${CYAN}     Selecione o Restaurante GrillFlow (WPF):     ${NC}"
    echo ""
    local i
    for ((i=0; i<count; i++)); do
      echo -e "  ${CYAN}[$((i+1))]${NC} ${slugs[i]} (${names[i]})"
    done
    [[ -n "$filter" ]] && echo -e "  ${YELLOW}Filtro ativo: ${filter}${NC}"
    [[ -n "$last" ]] && echo -e "  ${CYAN}[L]${NC} Último slug: ${last}"
    echo -e "  ${CYAN}[F]${NC} Filtrar lista"
    echo -e "  ${CYAN}[M]${NC} Digitar slug manualmente"
    echo -e "  ${RED}[0]${NC} Cancelar"
    echo ""
    read -r -p "Opcao: " opt

    if [[ "$opt" =~ ^[0-9]+$ ]] && (( opt >= 1 && opt <= count )); then
      save_state_slug "${slugs[$((opt-1))]}"
      echo "${slugs[$((opt-1))]}"
      return
    elif [[ "$opt" =~ ^[fF]$ ]]; then
      read -r -p "Filtrar por: " filter
    elif [[ "$opt" =~ ^[mM]$ ]]; then
      read -r -p "Digite o slug: " preferred
      preferred=$(echo "$preferred" | tr '[:upper:]' '[:lower:]' | xargs)
      if [[ -n "$preferred" ]] && validate_slug "$preferred"; then
        save_state_slug "$preferred"
        echo "$preferred"
        return
      fi
      echo -e "${RED}Slug inválido.${NC}" >&2
      exit 1
    elif [[ "$opt" =~ ^[lL]$ ]] && [[ -n "$last" ]]; then
      if validate_slug "$last"; then
        echo "$last"
        return
      fi
      exit 1
    elif [[ "$opt" == "0" ]]; then
      exit 1
    else
      echo -e "${RED}Opção inválida.${NC}"
    fi
  done
}

ACTION="${1:-run}"
SLUG=""

case "$ACTION" in
  publish)
    SLUG="${2:-}"
    ;;
  last)
    ACTION="run"
    SLUG="$(load_state_slug || true)"
    [[ -z "$SLUG" ]] && { echo -e "${RED}Nenhum slug salvo.${NC}" >&2; exit 1; }
    ;;
  run)
    SLUG="${2:-}"
    ;;
  *)
    # ./run.sh bragas  => slug direto
    if validate_slug "$ACTION" 2>/dev/null || [[ "$ACTION" != "run" && "$ACTION" != "publish" ]]; then
      SLUG="$ACTION"
      ACTION="run"
    fi
    ;;
esac

DOTNET="$(find_dotnet)"
RESOLVED="$(select_org "$SLUG")"
set_appsettings "$RESOLVED"

if [[ "$ACTION" == "publish" ]]; then
  OUT="$ROOT/publish/$RESOLVED"
  mkdir -p "$OUT"
  echo -e "${GREEN}Publicando Release em ${OUT} ...${NC}"
  "$DOTNET" publish "$APP_PROJECT" -c Release -r win-x64 --self-contained false -o "$OUT"
  echo -e "${GREEN}Pronto: ${OUT}/GrillFlow.exe${NC}"
else
  echo -e "${GREEN}Iniciando GrillFlow WPF para '${RESOLVED}'...${NC}"
  cd "$ROOT"
  "$DOTNET" run --project "$APP_PROJECT"
fi
