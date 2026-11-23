#!/usr/bin/env bash
# xdev restore — re-create herdr workspaces for xdev workspaces not currently open
source "$(dirname "$0")/helpers.sh"

if [[ ! -d "$XDEV_BASE" ]]; then
  _notify_error "xdev restore" "No workspaces directory found"
  exit 1
fi

# Get existing herdr workspace labels
existing=$("$HERDR_BIN_PATH" workspace list 2>/dev/null | python3 -c "
import json, sys
data = json.load(sys.stdin)
workspaces = data if isinstance(data, list) else data.get('result', {}).get('workspaces', [])
for ws in workspaces:
    label = ws.get('label', '')
    if label:
        print(label)
" 2>/dev/null || true)

created=0
skipped=0

for cfg in "$XDEV_BASE"/*/.xdev.yaml; do
  [[ -f "$cfg" ]] || continue
  ws_dir="$(dirname "$cfg")"
  name="$(basename "$ws_dir")"

  # Check if already open in herdr
  if echo "$existing" | grep -qxF "$name"; then
    skipped=$((skipped + 1))
    continue
  fi

  # Create herdr workspace
  if "$HERDR_BIN_PATH" workspace create --cwd "$ws_dir" --label "$name" --no-focus 2>/dev/null; then
    created=$((created + 1))
  fi
done

_notify "xdev restore" "$created created, $skipped already open"
