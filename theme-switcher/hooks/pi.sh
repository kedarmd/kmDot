#!/usr/bin/env bash

# This file is sourced by theme-switcher/main.sh; keep implementation isolated
# so helper variables and failures cannot leak into sibling theme hooks.
_kmdot_apply_pi_theme() (
  set -euo pipefail

  local theme="${1:-}"
  case "$theme" in
    catppuccin|everforest|nord|tokyonight) ;;
    *)
      echo "ERROR: Unsupported Pi theme '$theme'." >&2
      return 1
      ;;
  esac

  local agent_dir="${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}"
  local settings_file="$agent_dir/settings.json"
  local theme_source="$HOME/.config/kmdot/themes/$theme/pi.json"

  # Pi is opt-in: don't create its agent directory or settings for users who
  # have not configured it. Existing custom themes are never replaced.
  if [[ ! -d "$agent_dir" || ! -f "$settings_file" ]]; then
    echo "(Pi not configured — skipping)" >&2
    return 0
  fi

  if [[ ! -f "$theme_source" ]]; then
    echo "ERROR: Missing Pi theme source: $theme_source" >&2
    return 1
  fi

  node - "$theme_source" "$agent_dir" "kmdot-$theme" <<'NODE'
const fs = require("node:fs");
const path = require("node:path");

const [sourcePath, agentDir, themeName] = process.argv.slice(2);
const settingsPath = path.join(agentDir, "settings.json");
const themesDir = path.join(agentDir, "themes");
const themePath = path.join(themesDir, `${themeName}.json`);
const theme = JSON.parse(fs.readFileSync(sourcePath, "utf8"));
if (theme.name !== themeName || !theme.colors || typeof theme.colors !== "object") {
  throw new Error(`Invalid Pi theme source for '${themeName}'`);
}

const settingsStat = fs.statSync(settingsPath);
const settings = JSON.parse(fs.readFileSync(settingsPath, "utf8"));
if (!settings || Array.isArray(settings) || typeof settings !== "object") {
  throw new Error("Pi settings must contain a JSON object");
}
settings.theme = themeName;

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

fs.mkdirSync(themesDir, { recursive: true });
const themeMode = fs.existsSync(themePath) ? fs.statSync(themePath).mode & 0o777 : 0o644;
atomicWrite(themePath, `${JSON.stringify(theme, null, 2)}\n`, themeMode);
atomicWrite(settingsPath, `${JSON.stringify(settings, null, 2)}\n`, settingsStat.mode & 0o777);
NODE

  echo "✓ Pi theme updated to: kmdot-$theme (new sessions; use /settings in an active session)"
)

_pi_theme_had_errexit=0
case $- in *e*) _pi_theme_had_errexit=1 ;; esac
set +e
_kmdot_apply_pi_theme "$@"
_pi_theme_status=$?
if [[ "$_pi_theme_had_errexit" == 1 ]]; then
  set -e
fi
unset -f _kmdot_apply_pi_theme _pi_theme_had_errexit
return "$_pi_theme_status"
