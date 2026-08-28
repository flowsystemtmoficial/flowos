#!/bin/bash

check_prereqs() {
  local scope=${1:-all}
  local missing=()

  if [[ "$scope" == "all" || "$scope" == flutter ]]; then
    command -v flutter >/dev/null 2>&1 || missing+=("flutter")
  fi

  if [[ "$scope" == "all" || "$scope" == node ]]; then
    command -v node >/dev/null 2>&1 || missing+=("node")
  fi

  if [[ "$scope" == "vercel" ]]; then
    command -v vercel >/dev/null 2>&1 || missing+=("vercel")
  fi

  if [[ "$scope" == "adb" ]]; then
    command -v adb >/dev/null 2>&1 || missing+=("adb")
  fi

  if [ ${#missing[@]} -gt 0 ]; then
    echo -e "${RED}Ferramentas ausentes: ${missing[*]}${NC}"
    return 1
  fi

  return 0
}

check_api_reachable() {
  local url=$1
  curl -k -s -o /dev/null -w "%{http_code}" --connect-timeout 3 "$url" 2>/dev/null | grep -qE '^[23]'
}

offer_start_local_server() {
  if check_api_reachable "${LOCAL_API_URL}/"; then
    echo -e "${GREEN}Servidor local detectado em ${LOCAL_API_URL}${NC}"
    return 0
  fi

  echo -e "${YELLOW}Servidor local não está rodando em ${LOCAL_API_URL}.${NC}"
  if confirm "Deseja iniciar o servidor local agora?" "n"; then
    echo -e "${CYAN}Iniciando servidor em segundo plano...${NC}"
    (cd "${ROOT_DIR}/servidor" && npm run dev >/tmp/fgaos-server.log 2>&1 &)
    local waited=0
    while [ "$waited" -lt 15 ]; do
      sleep 1
      waited=$((waited + 1))
      if check_api_reachable "${LOCAL_API_URL}/"; then
        echo -e "${GREEN}Servidor local iniciado.${NC}"
        return 0
      fi
    done
    echo -e "${RED}Não foi possível iniciar o servidor. Veja /tmp/fgaos-server.log${NC}"
    return 1
  fi
  return 0
}
