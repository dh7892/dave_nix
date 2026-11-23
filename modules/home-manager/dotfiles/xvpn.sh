#!/usr/bin/env bash
# xvpn — manage multiple OpenVPN connections concurrently
#
# Usage:
#   xvpn up <profile>        Start a VPN tunnel (background daemon)
#   xvpn down <profile>      Stop a running tunnel
#   xvpn status              Show all active tunnels
#   xvpn check <profile>     Exit 0 if tunnel is up, 1 if not
#   xvpn ensure <profile>    Start tunnel only if not already up
#   xvpn logs <profile>      Tail the tunnel log
#
# Profiles are .ovpn filenames (without extension) from:
#   ~/Documents/code/xelix/access-scripts/
#
# This script re-execs itself under sudo if not already root,
# so the user sees a single TouchID/password prompt up front.

set -euo pipefail

# --- Re-exec as root if needed (preserving $HOME for OVPN_DIR) ---
if [[ $EUID -ne 0 ]]; then
  exec sudo --preserve-env=HOME "$0" "$@"
fi

OVPN_DIR="${HOME}/Documents/code/xelix/access-scripts"
RUN_DIR="/tmp/xvpn"
RESOLVER_DIR="/etc/resolver"

mkdir -p "$RUN_DIR"

pid_file() { echo "$RUN_DIR/$1.pid"; }
log_file() { echo "$RUN_DIR/$1.log"; }

# Extract the pushed DNS server from the openvpn log and configure
# macOS split-DNS so *.xelix.com queries go through the VPN.
setup_dns() {
  local profile="$1"
  local dns_ip
  dns_ip=$(grep -o 'dhcp-option DNS [0-9.]*' "$(log_file "$profile")" | head -1 | awk '{print $3}')
  if [[ -n "$dns_ip" ]]; then
    mkdir -p "$RESOLVER_DIR"
    printf 'nameserver %s\n' "$dns_ip" > "${RESOLVER_DIR}/production.xelix.com"
    echo "  DNS: *.production.xelix.com → $dns_ip"
  fi
}

teardown_dns() {
  rm -f "${RESOLVER_DIR}/production.xelix.com"
}

# Check if any xvpn tunnels are still running (used to decide
# whether to remove the DNS resolver on tunnel down).
any_tunnels_running() {
  for pf in "$RUN_DIR"/*.pid; do
    [[ -f "$pf" ]] || continue
    if kill -0 "$(cat "$pf")" 2>/dev/null; then
      return 0
    fi
  done
  return 1
}

is_running() {
  local pf
  pf="$(pid_file "$1")"
  if [[ -f "$pf" ]] && kill -0 "$(cat "$pf")" 2>/dev/null; then
    return 0
  fi
  return 1
}

cmd_up() {
  local profile="$1"
  local ovpn="$OVPN_DIR/${profile}.ovpn"

  if [[ ! -f "$ovpn" ]]; then
    echo "Error: no config found at $ovpn" >&2
    echo "Available profiles:" >&2
    find "$OVPN_DIR" -maxdepth 1 -name '*.ovpn' -exec basename {} .ovpn \; | sort | sed 's/^/  /' >&2
    exit 1
  fi

  if is_running "$profile"; then
    echo "✓ $profile is already connected (pid $(cat "$(pid_file "$profile")"))"
    return 0
  fi

  echo "Starting $profile..."
  openvpn \
    --config "$ovpn" \
    --daemon "xvpn-${profile}" \
    --writepid "$(pid_file "$profile")" \
    --log "$(log_file "$profile")"

  # Wait up to 15s for the tunnel to initialise
  local attempts=0
  while [[ $attempts -lt 15 ]]; do
    if is_running "$profile" && grep -q "Initialization Sequence Completed" "$(log_file "$profile")" 2>/dev/null; then
      echo "✓ $profile connected (pid $(cat "$(pid_file "$profile")"))"
      setup_dns "$profile"
      return 0
    fi
    sleep 1
    ((++attempts))
  done

  # Check if the process is at least running even if init not logged
  if is_running "$profile"; then
    echo "⚠ $profile started (pid $(cat "$(pid_file "$profile")")) but init sequence not confirmed yet"
    echo "  Check: xvpn logs $profile"
    return 0
  fi

  echo "✗ $profile failed to start. Check log:" >&2
  tail -5 "$(log_file "$profile")" 2>/dev/null >&2
  exit 1
}

cmd_down() {
  local profile="$1"
  local pf
  pf="$(pid_file "$profile")"

  if ! is_running "$profile"; then
    echo "$profile is not running"
    rm -f "$pf" "$(log_file "$profile")"
    return 0
  fi

  echo "Stopping $profile (pid $(cat "$pf"))..."
  kill "$(cat "$pf")" 2>/dev/null || true
  rm -f "$pf"
  # Only remove DNS resolver if no other tunnels are running
  if ! any_tunnels_running; then
    teardown_dns
  fi
  echo "✓ $profile stopped"
}

cmd_status() {
  local found=0
  for pf in "$RUN_DIR"/*.pid; do
    [[ -f "$pf" ]] || continue
    local name pid
    name="$(basename "$pf" .pid)"
    pid="$(cat "$pf")"
    if kill -0 "$pid" 2>/dev/null; then
      echo "● $name  (pid $pid)"
      found=1
    else
      # Stale pid file
      rm -f "$pf"
    fi
  done
  if [[ $found -eq 0 ]]; then
    echo "No active VPN tunnels"
  fi
}

cmd_check() {
  is_running "$1"
}

cmd_ensure() {
  if is_running "$1"; then
    echo "✓ $1 already connected"
  else
    cmd_up "$1"
  fi
}

cmd_logs() {
  local lf
  lf="$(log_file "$1")"
  if [[ -f "$lf" ]]; then
    tail -f "$lf"
  else
    echo "No log file for $1"
    exit 1
  fi
}

case "${1:-}" in
  up)      cmd_up "${2:?profile required}" ;;
  down)    cmd_down "${2:?profile required}" ;;
  status)  cmd_status ;;
  check)   cmd_check "${2:?profile required}" ;;
  ensure)  cmd_ensure "${2:?profile required}" ;;
  logs)    cmd_logs "${2:?profile required}" ;;
  *)
    echo "Usage: xvpn {up|down|status|check|ensure|logs} [profile]"
    echo ""
    echo "Available profiles:"
    find "$OVPN_DIR" -maxdepth 1 -name '*.ovpn' -exec basename {} .ovpn \; | sort | sed 's/^/  /'
    exit 1
    ;;
esac
