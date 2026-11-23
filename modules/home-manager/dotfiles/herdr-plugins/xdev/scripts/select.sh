#!/usr/bin/env bash
# xdev select — forward canonical ports to the focused workspace
source "$(dirname "$0")/helpers.sh"

name=$(_xdev_name_from_context)

if [[ -z "$name" ]]; then
  _notify_error "xdev select" "Not an xdev workspace (focused: $(_workspace_label))"
  exit 1
fi

_ensure_xelix_path "$XDEV_BASE/$name"

slot=$(_xdev_get_slot "$name")
django_port=$((XDEV_PORT_BASE_DJANGO + slot))
frontend_port=$((XDEV_PORT_BASE_FRONTEND + slot))

# Kill existing forwards
pkill -f "socat.*TCP-LISTEN:8000" 2>/dev/null || true
pkill -f "socat.*TCP-LISTEN:3000" 2>/dev/null || true

# Wait briefly for ports to release
sleep 0.5

# Force kill if lingering
if lsof -i :8000 -sTCP:LISTEN &>/dev/null || lsof -i :3000 -sTCP:LISTEN &>/dev/null; then
  pkill -9 -f "socat.*TCP-LISTEN:8000" 2>/dev/null || true
  pkill -9 -f "socat.*TCP-LISTEN:3000" 2>/dev/null || true
  sleep 0.3
fi

# Start new forwards as fully detached daemons
# Using nohup + redirects + & + disown equivalent via setsid-style launch
nohup socat TCP-LISTEN:8000,fork,reuseaddr TCP:localhost:$django_port </dev/null >/dev/null 2>&1 &
nohup socat TCP-LISTEN:3000,fork,reuseaddr TCP:localhost:$frontend_port </dev/null >/dev/null 2>&1 &

# Record active workspace
echo "$name" > "$XDEV_BASE/.active-workspace"

# Update sidebar indicator — clear ★ from all workspaces, set on the new one
workspace_id=$(echo "$HERDR_PLUGIN_CONTEXT_JSON" | python3 -c "import json,sys; print(json.load(sys.stdin).get('workspace_id',''))" 2>/dev/null)

# Clear xdev token from all workspaces
all_workspaces=$( "$HERDR_BIN_PATH" workspace list 2>/dev/null | python3 -c "
import json,sys
data = json.load(sys.stdin)
workspaces = data if isinstance(data, list) else data.get('result', {}).get('workspaces', [])
for ws in workspaces:
    print(ws.get('workspace_id', ''))
" 2>/dev/null )

for ws_id in $all_workspaces; do
  "$HERDR_BIN_PATH" workspace report-metadata "$ws_id" --source "xdev" --clear-token "xdev" 2>/dev/null || true
done

# Set ★ on the selected workspace
if [[ -n "$workspace_id" ]]; then
  "$HERDR_BIN_PATH" workspace report-metadata "$workspace_id" --source "xdev" --token "xdev=★" 2>/dev/null || true
fi

_notify "xdev select: $name" "localhost:8000→:$django_port  localhost:3000→:$frontend_port"
