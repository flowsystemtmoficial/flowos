#!/usr/bin/env bash
# Ponte stdio → MCP HTTPS da VPS FGAOS para o Cursor.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
ENV_FILE="$PROJECT_ROOT/servidor/.env"
BRIDGE="$PROJECT_ROOT/servidor/scripts/admin/mcp-bridge.js"

if [[ -f "$ENV_FILE" ]]; then
  set -a
  # shellcheck disable=SC1090
  source "$ENV_FILE"
  set +a
fi

if [[ -z "${MCP_SECRET_TOKEN:-}" ]]; then
  echo "❌ MCP_SECRET_TOKEN não encontrado em servidor/.env" >&2
  echo "   Adicione: MCP_SECRET_TOKEN=\"seu_token_aqui\"" >&2
  exit 1
fi

export MCP_SERVER_URL="${MCP_SERVER_URL:-https://api.fgaos.com.br/mcp}"

exec node "$BRIDGE"
