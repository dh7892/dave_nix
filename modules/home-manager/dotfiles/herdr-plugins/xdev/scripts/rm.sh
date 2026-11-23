#!/usr/bin/env bash
# xdev rm — stop services and remove the focused xdev workspace
source "$(dirname "$0")/helpers.sh"

name=$(_xdev_name_from_context)

if [[ -z "$name" ]]; then
  _notify_error "xdev rm" "Not an xdev workspace (focused: $(_workspace_label))"
  exit 1
fi

ws_dir="$XDEV_BASE/$name"
_ensure_xelix_path "$ws_dir"

# Stop services if running
if _xdev_is_running "$name"; then
  pc_port=$(_xdev_pc_port "$name")
  process-compose down -p "$pc_port" 2>/dev/null || true
fi

# Stop opensearch container
podman rm -f "xelix-opensearch-${name}" 2>/dev/null || true

# Clear selection if this was active
if [[ -f "$XDEV_BASE/.active-workspace" ]]; then
  active=$(cat "$XDEV_BASE/.active-workspace")
  if [[ "$active" == "$name" ]]; then
    pkill -f "socat.*TCP-LISTEN:8000" 2>/dev/null || true
    pkill -f "socat.*TCP-LISTEN:3000" 2>/dev/null || true
    rm -f "$XDEV_BASE/.active-workspace" "$XDEV_BASE/.active-forwards"
  fi
fi

# Close the herdr workspace
workspace_id=$(echo "$HERDR_PLUGIN_CONTEXT_JSON" | python3 -c "import json,sys; print(json.load(sys.stdin).get('workspace_id',''))" 2>/dev/null)
if [[ -n "$workspace_id" ]]; then
  "$HERDR_BIN_PATH" workspace close "$workspace_id" 2>/dev/null || true
fi

# Remove files
rm -rf "$ws_dir"

_notify "xdev rm" "Workspace '$name' removed"
