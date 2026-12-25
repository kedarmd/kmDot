#!/usr/bin/env bash
set -e

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
GHOSTTY_CONFIG_DIR="$HOME/.config/ghostty"
KMDOT_GHOSTTY_CONFIG_DIR="$HOME/.config/kmdot/ghostty"

mkdir -p "$HOME/.config/kmdot"

SAVED_THEME_LINE=""
if [ -f "$KMDOT_GHOSTTY_CONFIG_DIR/config" ]; then
  SAVED_THEME_LINE="$(grep '^theme = ' "$KMDOT_GHOSTTY_CONFIG_DIR/config" | head -n 1 || true)"
fi

rm -rf "$KMDOT_GHOSTTY_CONFIG_DIR"
rm -rf "$GHOSTTY_CONFIG_DIR"

cp -r "$REPO_DIR/config/ghostty" "$KMDOT_GHOSTTY_CONFIG_DIR"

if [ -n "$SAVED_THEME_LINE" ]; then
  awk -v line="$SAVED_THEME_LINE" '/^theme = / && !done { print line; done=1; next } { print }' \
    "$KMDOT_GHOSTTY_CONFIG_DIR/config" > "$KMDOT_GHOSTTY_CONFIG_DIR/config.tmp"
  mv "$KMDOT_GHOSTTY_CONFIG_DIR/config.tmp" "$KMDOT_GHOSTTY_CONFIG_DIR/config"
fi

ln -sf "$KMDOT_GHOSTTY_CONFIG_DIR" "$GHOSTTY_CONFIG_DIR"

echo "kmDot ghostty config synced!!!"

