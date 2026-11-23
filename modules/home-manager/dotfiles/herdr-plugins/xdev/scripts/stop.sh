#!/usr/bin/env bash
# xdev stop — stop infrastructure services for the focused workspace
source "$(dirname "$0")/helpers.sh"

name=$(_xdev_name_from_context)

if [[ -z "$name" ]]; then
  _notify_error "xdev stop" "Not an xdev workspace (focused: $(_workspace_label))"
  exit 1
fi

_ensure_xelix_path "$XDEV_BASE/$name"

if ! _xdev_is_running "$name"; then
  _notify "xdev stop" "Services not running for '$name'"
  exit 0
fi

pc_port=$(_xdev_pc_port "$name")
process-compose down -p "$pc_port" 2>/dev/null

_notify "xdev stop: $name" "Services stopped"
