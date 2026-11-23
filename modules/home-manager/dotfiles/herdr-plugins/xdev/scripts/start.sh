#!/usr/bin/env bash
# xdev start — start infrastructure services for the focused workspace
source "$(dirname "$0")/helpers.sh"

name=$(_xdev_name_from_context)

if [[ -z "$name" ]]; then
  _notify_error "xdev start" "Not an xdev workspace (focused: $(_workspace_label))"
  exit 1
fi

_ensure_xelix_path "$XDEV_BASE/$name"

ws_dir="$XDEV_BASE/$name"

if [[ ! -f "$ws_dir/process-compose.yaml" ]]; then
  _notify_error "xdev start" "No process-compose.yaml found for '$name'"
  exit 1
fi

# Check if already running
if _xdev_is_running "$name"; then
  _notify "xdev start" "Services already running for '$name'"
  exit 0
fi

pc_port=$(_xdev_pc_port "$name")

# Start process-compose detached
nohup process-compose up -f "$ws_dir/process-compose.yaml" -p "$pc_port" --detached </dev/null >/dev/null 2>&1 &
wait $!

_notify "xdev start: $name" "Services starting on PC port $pc_port"
