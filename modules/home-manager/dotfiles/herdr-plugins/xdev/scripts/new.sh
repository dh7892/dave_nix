#!/usr/bin/env bash
# xdev new — create a new workspace (opens in a plugin pane for interactive input)
source "$(dirname "$0")/helpers.sh"

# For 'new' we need a workspace name. Since plugin actions can't do interactive
# prompts natively, we open a pane with a shell that runs xdev new.
# The user types the name interactively there.

# Open a new pane in the current workspace running xdev new interactively
# We need xshell (nix shell) to have access to xdev, so we run through it.
"$HERDR_BIN_PATH" pane split --direction down --cwd "$XDEV_BASE" 2>/dev/null

# Send the xdev new command (user will be prompted for name/credentials)
# Actually, since the pane starts a fresh shell, we just notify the user
_notify "xdev new" "A shell has been opened — run: xdev new <name>"
