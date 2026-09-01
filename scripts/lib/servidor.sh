#!/bin/bash

deploy_servidor_vps() {
  local deploy_script="${ROOT_DIR}/servidor/deploy_vps.sh"

  if [ ! -f "$deploy_script" ]; then
    echo -e "${RED}Script não encontrado: ${deploy_script}${NC}"
    return 1
  fi

  command -v ssh >/dev/null 2>&1 || { echo -e "${RED}SSH não encontrado.${NC}"; return 1; }
  command -v rsync >/dev/null 2>&1 || { echo -e "${RED}rsync não encontrado.${NC}"; return 1; }

  echo -e "${GREEN}Deploy backend → VPS (${VPS_IP:-167.172.136.42})${NC}"
  bash "$deploy_script" "$@"
}
