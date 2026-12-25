#!/usr/bin/env bash

# Exit on Error
set -e

# --- 1. Define the directory where this script is located ---
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" &> /dev/null && pwd)"

THEME="$1"

# Replacing the shell process while the Wayland session lock is held can leave
# a secure but blank lock surface. Theme changes must happen after unlock.
if quickshell ipc call lockscreen isLocked 2>/dev/null | rg -q 'true'; then
  echo "ERROR: unlock the session before changing themes" >&2
  exit 1
fi

# --- 2. Use the absolute path for sourcing the hook scripts ---
. "$SCRIPT_DIR/hooks/nvim.sh" "$THEME"
. "$SCRIPT_DIR/hooks/starship.sh" "$THEME"
. "$SCRIPT_DIR/hooks/tmux.sh" "$THEME"
. "$SCRIPT_DIR/hooks/ghostty.sh" "$THEME"
. "$SCRIPT_DIR/hooks/herdr.sh" "$THEME"
. "$SCRIPT_DIR/hooks/herdr-app.sh" "$THEME"
. "$SCRIPT_DIR/hooks/quickshell.sh" "$THEME"
. "$SCRIPT_DIR/hooks/hyprland.sh" "$THEME"
. "$SCRIPT_DIR/hooks/wallpapers.sh" "$THEME"
. "$SCRIPT_DIR/hooks/sddm.sh" "$THEME"
. "$SCRIPT_DIR/hooks/btop.sh" "$THEME"
. "$SCRIPT_DIR/hooks/opencode.sh" "$THEME"
. "$SCRIPT_DIR/hooks/pi.sh" "$THEME"
. "$SCRIPT_DIR/hooks/zed.sh" "$THEME"
. "$SCRIPT_DIR/hooks/antigravity.sh" "$THEME"
# Headless runs (SSH, fresh --all before first login) have no notification
# daemon; the theme files are all written by now, so never fail here.
notify-send "$THEME theme applied" 2>/dev/null || true
