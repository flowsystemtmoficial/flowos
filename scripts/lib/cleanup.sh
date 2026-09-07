#!/bin/bash

CLEANUP_HANDLERS=()

register_cleanup() {
  CLEANUP_HANDLERS+=("$1")
}

run_cleanup() {
  local handler
  for handler in "${CLEANUP_HANDLERS[@]}"; do
    eval "$handler" 2>/dev/null || true
  done
}

restore_git() {
  if [ -d "${ROOT_DIR}/.git_temp" ]; then
    mv "${ROOT_DIR}/.git_temp" "${ROOT_DIR}/.git" 2>/dev/null
  fi
}

restore_frontend_assets() {
  if [ -d "${ROOT_DIR}/frontend" ]; then
    local lock="${ROOT_DIR}/frontend/.asset_filter.lock"
    if [ -f "$lock" ]; then
      local pid
      pid=$(tr -dc '0-9' < "$lock" 2>/dev/null || true)
      if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
        echo "⏭️  Filtro de assets ativo (pid $pid) — não restaurar no meio do build"
        return 0
      fi
    fi
    (cd "${ROOT_DIR}/frontend" && node scripts/filter_assets.js restore 2>/dev/null || true)
    (cd "${ROOT_DIR}/frontend" && git checkout -- web/index.html web/manifest.json web/favicon.png web/icons/ 2>/dev/null || true)
  fi
}

register_cleanup restore_git
register_cleanup restore_frontend_assets
trap run_cleanup EXIT SIGINT SIGTERM
