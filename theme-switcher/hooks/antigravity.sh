#!/usr/bin/env bash

# This file is sourced by theme-switcher/main.sh; keep implementation isolated
# so helper variables and failures cannot leak into sibling theme hooks.
_kmdot_apply_antigravity_theme() (
  set -euo pipefail

  local theme="${1:-}"
  local theme_source="$HOME/.config/kmdot/themes/$theme/antigravity.json"
  local config_file="$HOME/.gemini/config/config.json"
  local storage_file="$HOME/.config/Antigravity/app_storage.json"

  if [[ ! -f "$theme_source" ]]; then
    echo "ERROR: Theme '$theme' does not exist for antigravity." >&2
    return 1
  fi

  # Antigravity is opt-in: skip when it was never installed/configured.
  if [[ ! -f "$config_file" && ! -f "$storage_file" ]]; then
    echo "(Antigravity not configured — skipping)" >&2
    return 0
  fi

  local preset
  preset="$(node - "$theme_source" "$config_file" "$storage_file" <<'NODE'
const fs = require("node:fs");

const [sourcePath, configPath, storagePath] = process.argv.slice(2);
const source = JSON.parse(fs.readFileSync(sourcePath, "utf8"));
const required = [
  "preset",
  "background",
  "foregroundOverride",
  "primary",
  "primaryForegroundOverride",
  "codeForegroundOverride",
];
for (const key of required) {
  if (typeof source[key] !== "string" || source[key].length === 0) {
    throw new Error(`Invalid Antigravity theme source: missing '${key}'`);
  }
}

function readJsonObject(filePath) {
  const raw = fs.readFileSync(filePath, "utf8");
  const parsed = JSON.parse(raw);
  if (!parsed || Array.isArray(parsed) || typeof parsed !== "object") {
    throw new Error(`${filePath} must contain a JSON object`);
  }
  return parsed;
}

function atomicWrite(filePath, contents, mode) {
  const tempPath = `${filePath}.tmp-${process.pid}`;
  try {
    fs.writeFileSync(tempPath, contents, { mode });
    fs.chmodSync(tempPath, mode);
    fs.renameSync(tempPath, filePath);
  } catch (error) {
    try { fs.unlinkSync(tempPath); } catch {}
    throw error;
  }
}

if (fs.existsSync(configPath)) {
  const stat = fs.statSync(configPath);
  const config = readJsonObject(configPath);
  if (!config.userSettings || Array.isArray(config.userSettings) || typeof config.userSettings !== "object") {
    config.userSettings = {};
  }
  config.userSettings.customThemeSeedsDark = {
    background: source.background,
    codeForegroundOverride: source.codeForegroundOverride,
    foregroundOverride: source.foregroundOverride,
    preset: source.preset,
    primary: source.primary,
    primaryForegroundOverride: source.primaryForegroundOverride,
  };
  atomicWrite(configPath, `${JSON.stringify(config, null, 2)}`, stat.mode & 0o777);
}

if (fs.existsSync(storagePath)) {
  const stat = fs.statSync(storagePath);
  const storage = readJsonObject(storagePath);
  storage["theme-preset-dark"] = source.preset;
  storage.hubSurfaceBackgroundColor = source.background.toUpperCase();
  atomicWrite(storagePath, `${JSON.stringify(storage, null, 2)}`, stat.mode & 0o777);
}

process.stdout.write(source.preset);
NODE
)"

  echo "✓ Antigravity theme updated to: $preset (applies on next launch/reload)"
)

_antigravity_theme_had_errexit=0
case $- in *e*) _antigravity_theme_had_errexit=1 ;; esac
set +e
_kmdot_apply_antigravity_theme "$@"
_antigravity_theme_status=$?
if [[ "$_antigravity_theme_had_errexit" == 1 ]]; then
  set -e
fi
unset -f _kmdot_apply_antigravity_theme _antigravity_theme_had_errexit
return "$_antigravity_theme_status"
