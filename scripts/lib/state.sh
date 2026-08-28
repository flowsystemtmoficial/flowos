#!/bin/bash

save_state() {
  local key=$1
  local value=$2
  mkdir -p "$FGAOS_STATE_DIR"
  if [ ! -f "$FGAOS_STATE_FILE" ]; then
    echo '{}' > "$FGAOS_STATE_FILE"
  fi
  node -e "
    const fs = require('fs');
    const file = process.argv[1];
    const key = process.argv[2];
    const value = process.argv[3];
    const data = JSON.parse(fs.readFileSync(file, 'utf8'));
    data[key] = value;
    fs.writeFileSync(file, JSON.stringify(data, null, 2));
  " "$FGAOS_STATE_FILE" "$key" "$value" 2>/dev/null || true
}

load_state() {
  local key=$1
  if [ ! -f "$FGAOS_STATE_FILE" ]; then
    return 1
  fi
  node -e "
    const fs = require('fs');
    const data = JSON.parse(fs.readFileSync(process.argv[1], 'utf8'));
    const value = data[process.argv[2]];
    if (value !== undefined && value !== null && value !== '') process.stdout.write(String(value));
  " "$FGAOS_STATE_FILE" "$key" 2>/dev/null
}
