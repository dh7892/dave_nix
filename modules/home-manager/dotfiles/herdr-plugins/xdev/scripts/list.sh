#!/usr/bin/env bash
# xdev list — show all workspaces with status (output via notification)
source "$(dirname "$0")/helpers.sh"

if [[ ! -d "$XDEV_BASE" ]]; then
  _notify "xdev list" "No workspaces found"
  exit 0
fi

active=""
[[ -f "$XDEV_BASE/.active-workspace" ]] && active=$(cat "$XDEV_BASE/.active-workspace")

lines=""
for cfg in "$XDEV_BASE"/*/.xdev.yaml; do
  [[ -f "$cfg" ]] || continue
  ws_dir="$(dirname "$cfg")"
  name="$(basename "$ws_dir")"
  slot=$(grep '^slot:' "$cfg" | awk '{print $2}')
  
  status="stopped"
  pc_port=$((XDEV_PORT_BASE_PC + slot))
  if process-compose process list -p "$pc_port" &>/dev/null 2>&1; then
    status="running"
  fi

  selected=""
  [[ "$name" == "$active" ]] && selected=" ★"

  lines="${lines}${name} [${status}]${selected}\n"
done

if [[ -z "$lines" ]]; then
  _notify "xdev list" "No workspaces found"
else
  _notify "xdev workspaces" "$(echo -e "$lines")"
fi
