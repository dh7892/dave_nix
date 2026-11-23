#!/usr/bin/env bash
# Shared helpers for the xdev herdr plugin
# Sourced by all action scripts

set -euo pipefail

# Basic PATH for system tools
export PATH="$HOME/.nix-profile/bin:/etc/profiles/per-user/${USER:-$(whoami)}/bin:/nix/var/nix/profiles/default/bin:/usr/local/bin:/usr/bin:/bin:$PATH"

XDEV_BASE="${XDEV_BASE:-$HOME/Documents/code/xelix/workspaces}"
STATE_DIR="${HERDR_PLUGIN_STATE_DIR:-$HOME/.local/state/herdr/plugins/xdev}"

# Port base offsets (must match xdev.sh)
XDEV_PORT_BASE_PG=5440
XDEV_PORT_BASE_REDIS=6390
XDEV_PORT_BASE_RABBITMQ=5680
XDEV_PORT_BASE_OPENSEARCH=9210
XDEV_PORT_BASE_DJANGO=8010
XDEV_PORT_BASE_FRONTEND=3010
XDEV_PORT_BASE_PC=8080

# ─── PATH caching for xelix tools ─────────────────────────────────────────

_ensure_xelix_path() {
  local ws_dir="${1:-}"
  local cache_file="$STATE_DIR/xelix-path-cache"
  
  # Try cached PATH first (valid for 1 hour)
  if [[ -f "$cache_file" ]]; then
    local age=$(($(date +%s) - $(stat -f %m "$cache_file" 2>/dev/null || echo 0)))
    if [[ $age -lt 3600 ]]; then
      export PATH="$(cat "$cache_file"):$PATH"
      return 0
    fi
  fi

  # Resolve via direnv (expensive, but cached)
  if [[ -n "$ws_dir" && -f "$ws_dir/.envrc" ]] && command -v direnv &>/dev/null; then
    local resolved_path
    resolved_path=$(DIRENV_LOG_FORMAT= direnv exec "$ws_dir" bash -c 'echo $PATH' 2>/dev/null) || true
    if [[ -n "$resolved_path" ]]; then
      mkdir -p "$STATE_DIR"
      echo "$resolved_path" > "$cache_file"
      export PATH="$resolved_path:$PATH"
      return 0
    fi
  fi

  # Fallback: scan nix store for known tools
  local tool_dirs=""
  for tool in socat process-compose podman; do
    local found
    found=$(find /nix/store -maxdepth 2 -name "$tool" -path "*/bin/$tool" 2>/dev/null | head -1)
    if [[ -n "$found" ]]; then
      tool_dirs="${tool_dirs:+$tool_dirs:}$(dirname "$found")"
    fi
  done
  if [[ -n "$tool_dirs" ]]; then
    export PATH="$tool_dirs:$PATH"
  fi
}

# ─── Context parsing ──────────────────────────────────────────────────────

_workspace_label() {
  if [[ -n "${HERDR_PLUGIN_CONTEXT_JSON:-}" ]]; then
    echo "$HERDR_PLUGIN_CONTEXT_JSON" | python3 -c "import json,sys; print(json.load(sys.stdin).get('workspace_label',''))" 2>/dev/null
  fi
}

_workspace_cwd() {
  if [[ -n "${HERDR_PLUGIN_CONTEXT_JSON:-}" ]]; then
    echo "$HERDR_PLUGIN_CONTEXT_JSON" | python3 -c "import json,sys; print(json.load(sys.stdin).get('workspace_cwd',''))" 2>/dev/null
  fi
}

_xdev_name_from_context() {
  local label
  label=$(_workspace_label)
  if [[ -n "$label" && -f "$XDEV_BASE/$label/.xdev.yaml" ]]; then
    echo "$label"
  fi
}

# ─── xdev helpers ─────────────────────────────────────────────────────────

_xdev_get_slot() {
  local name="$1"
  grep '^slot:' "$XDEV_BASE/$name/.xdev.yaml" 2>/dev/null | awk '{print $2}'
}

_xdev_pc_port() {
  local name="$1"
  local slot
  slot=$(_xdev_get_slot "$name")
  echo $((XDEV_PORT_BASE_PC + slot))
}

_xdev_is_running() {
  local name="$1"
  local pc_port
  pc_port=$(_xdev_pc_port "$name")
  process-compose process list -p "$pc_port" &>/dev/null 2>&1
}

# ─── Notification helper ──────────────────────────────────────────────────

_notify() {
  local title="$1"
  local body="${2:-}"
  "$HERDR_BIN_PATH" notification show --title "$title" --body "$body" 2>/dev/null || true
}

_notify_error() {
  local title="$1"
  local body="${2:-}"
  "$HERDR_BIN_PATH" notification show --title "✗ $title" --body "$body" 2>/dev/null || true
}
