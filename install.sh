#!/usr/bin/env bash

set -e
# pipefail: `curl -fsSL … | sh` must fail when the download fails (an empty
# stdin would otherwise make `sh` exit 0 — false success in ensure_mise).
set -o pipefail

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"

# Usage: ./install.sh                          (interactive gum choose over all groups)
#        ./install.sh --update-pi               (update Pi's official managed install)
#        ./install.sh --all                     (non-interactive, default groups only —
#                                               includes upstream installers for Herdr App,
#                                               OpenCode, Codex, Pi, and Zed;
#                                               no AUR)
#        ./install.sh --all [--themed-extras] [--server]
#                                               (defaults plus the given opt-in groups)
#        ./install.sh [--themed-extras] [--server]
#                                               (non-interactive, just the given opt-in groups)

echo '
██╗                   ██████╗              ██╗
██║                   ██╔══██╗             ██║
██║ ██╗ ████████████╗ ██║  ██║  ██████╗  ██████╗
█████╔╝ ██╔══██╔══██║ ██║  ██║ ██╔═══██╗ ╚═██╔═╝
██╔═██╗ ██║  ██║  ██║ ██████╔╝ ╚██████╔╝   ╚████╗
╚═╝ ╚═╝ ╚═╝  ╚═╝  ╚═╝ ╚═════╝   ╚═════╝     ╚═══╝
'

echo "kmDot package installer"
echo ""

# --- Args (parsed before any bootstrap so --help/usage is side-effect free) ---

MODE="default"
SELECTED=()
OPT_INS=()

for arg in "$@"; do
  case "$arg" in
    --all)
      [[ "$MODE" == "default" ]] && MODE="all"
      ;;
    --update-pi)
      [[ "$MODE" == "default" ]] && MODE="update-pi"
      ;;
    --themed-extras|--server)
      if [[ "$MODE" == "default" ]]; then MODE="interactive"; fi
      OPT_INS+=("${arg#--}")
      ;;
    -h|--help)
      sed -n '/^# Usage:/,/^$/p' "$0" | sed 's/^# \?//'
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      echo "Usage: ./install.sh [--all] [--update-pi] [--themed-extras] [--server]" >&2
      exit 2
      ;;
  esac
done

# --- Bootstrap: tools used by later install/config steps ---

BOOTSTRAP_PKGS=()
command -v curl >/dev/null 2>&1 || BOOTSTRAP_PKGS+=(curl)
command -v git >/dev/null 2>&1 || BOOTSTRAP_PKGS+=(git)
if [ ${#BOOTSTRAP_PKGS[@]} -gt 0 ]; then
  echo "Installing bootstrap tools from the official Arch repositories: ${BOOTSTRAP_PKGS[*]}"
  sudo pacman -S --noconfirm --needed "${BOOTSTRAP_PKGS[@]}"
fi

# --- Bootstrap: gum (needed by config scripts) ---

if ! command -v gum &>/dev/null; then
  echo "Installing gum..."
  sudo pacman -S --noconfirm --needed gum
  echo "gum installed."
fi

# --- Bootstrap: mise (sole Node provider) + Node.js ---
# mise owns Node — there is no pacman fallback. install.sh bootstraps mise
# itself, installs the pinned Node from .mise.toml, and pins it globally so
# GUI-launched processes (quickshell, keybind-spawned toggle.sh) resolve node
# through the shims dir on PATH (see config/hyprland/env.lua).
# Non-interactive throughout: shell activation only fires at prompt time, so
# everything here uses plain `mise` / `mise exec`, never activation.

export PATH="$HOME/.opencode/bin:$HOME/.local/bin:$PATH"

# Bootstrap: mise via the upstream install pipe. curl|sh here is an accepted
# risk (mise publishes no versioned checksums for the bootstrap script);
# every versioned payload below (zed installer) is pinned and the
# zed install script is hash-verified.
ensure_mise() {
  if command -v mise &>/dev/null; then
    echo "mise is already installed."
    return 0
  fi

  echo -n "Installing mise... "
  if err=$(curl -fsSL https://mise.run | sh 2>&1); then
    echo "done."
  else
    echo "FAILED"
    head -5 <<<"$err"
    echo "mise is required (sole Node provider) — aborting." >&2
    exit 1
  fi
}

ensure_node_via_mise() {
  echo "Ensuring Node.js 24 via mise..."
  if err=$(cd "$REPO_DIR" && mise install 2>&1); then
    # Global pin: shims resolve per-directory config, and GUI-launched
    # processes run outside the repo — without a global default, `node`
    # via shims finds no version there. Idempotent rewrite of one entry.
    if err=$(mise use -g node@24 2>&1); then
      if node_ver=$(cd "$REPO_DIR" && mise exec -- node --version 2>/dev/null) \
        && (cd "$REPO_DIR" && mise exec -- npm --version &>/dev/null) \
        && (cd /tmp && mise exec -- node --version &>/dev/null); then
        echo "Node.js installed ($node_ver, npm bundled)."
      else
        echo "mise installed Node but node/npm failed verification." >&2
        exit 1
      fi
    else
      echo "mise global node pin FAILED"
      head -5 <<<"$err"
      exit 1
    fi
  else
    echo "mise install FAILED"
    head -5 <<<"$err"
    exit 1
  fi
}

ensure_mise
ensure_node_via_mise

if [[ "$MODE" == "update-pi" ]]; then
  if [[ ! -f "$HOME/.pi/agent/install/managed-install.json" ]] \
    || ! grep -Eq '"kind"[[:space:]]*:[[:space:]]*"pi-managed-install"' "$HOME/.pi/agent/install/managed-install.json"; then
    echo "Pi does not have a verified managed installation. Run ./install.sh and select Pi first." >&2
    exit 1
  fi
  if ! command -v pi >/dev/null 2>&1; then
    echo "Pi's managed install is not on PATH. Add ~/.local/bin to PATH, then retry." >&2
    exit 1
  fi
  exec mise exec -- pi update
fi

# --- Package mapping ---
# Key = config directory name (matches sync/<name>.sh)
# Value = official pacman package name(s), space-separated for multi-package entries
# Empty value = config-only, skip with a note

declare -A PKGS
PKGS["fish"]="fish"
PKGS["ghostty"]="ghostty"
PKGS["herdr"]=""
PKGS["hyprland"]="hyprland hypridle hyprlock hyprshot awww"
PKGS["lazygit"]="lazygit"
PKGS["nvim"]="neovim gcc make ripgrep tree-sitter-cli unzip"
PKGS["quickshell"]="quickshell qt6-multimedia qt6-multimedia-ffmpeg qt6-5compat"
PKGS["sddm"]="sddm"
PKGS["starship"]="starship"
PKGS["tmux"]="tmux"
PKGS["xdg-desktop-portal"]="xdg-desktop-portal xdg-desktop-portal-hyprland"
PKGS["battery"]=""
PKGS["theme-switcher"]=""
PKGS["runtime"]="ttf-jetbrains-mono-nerd networkmanager network-manager-applet pipewire wireplumber pipewire-pulse bluez blueman wl-clipboard brightnessctl upower jq playerctl curl git ripgrep libnotify power-profiles-daemon lua gnome-keyring nautilus"
# Apps installed from upstream releases/installers; no package helper or AUR.
PKGS["opencode"]=""
PKGS["zed"]="rsync"
PKGS["herdr-app"]="libxcb libxkbcommon"
PKGS["codex"]=""
PKGS["pi"]=""
# Opt-in groups: visible in the picker, excluded from --all
PKGS["themed-extras"]="btop"
PKGS["server"]="tailscale jellyfin-server docker containerd"

# Canonical order for display (includes opt-in groups)
APPS=(
  "battery"
  "codex"
  "fish"
  "ghostty"
  "herdr"
  "herdr-app"
  "hyprland"
  "lazygit"
  "nvim"
  "opencode"
  "pi"
  "quickshell"
  "runtime"
  "sddm"
  "server"
  "starship"
  "theme-switcher"
  "themed-extras"
  "tmux"
  "xdg-desktop-portal"
  "zed"
)

# Default groups installed by --all (opt-in groups excluded).
# herdr-app/opencode/codex/pi/zed use official upstream/npm installers.
DEFAULT_APPS=(
  "battery"
  "codex"
  "fish"
  "ghostty"
  "herdr"
  "herdr-app"
  "hyprland"
  "lazygit"
  "nvim"
  "opencode"
  "pi"
  "quickshell"
  "runtime"
  "sddm"
  "starship"
  "theme-switcher"
  "tmux"
  "xdg-desktop-portal"
  "zed"
)

# --- Selection (APPS known here; interactive picker needs gum above) ---

if [[ "$MODE" == "all" ]]; then
  # Dedupe any overlapping default and opt-in groups.
  SELECTED=($(printf "%s\n" "${DEFAULT_APPS[@]}" "${OPT_INS[@]}" | awk '!seen[$0]++'))
elif [ ${#OPT_INS[@]} -gt 0 ]; then
  MODE="opt-in"
  SELECTED=("${OPT_INS[@]}")
fi

if [[ "$MODE" == "interactive" ]]; then
  while IFS= read -r app; do
    [ -n "$app" ] && SELECTED+=("$app")
  done < <(
    gum choose \
      --header="Select apps to install packages for:" \
      --unselected-prefix="[ ] " \
      --selected-prefix="[x] " \
      --no-limit \
      --height=$(( ${#APPS[@]} + 2 )) \
      "${APPS[@]}"
  )
fi

if [ ${#SELECTED[@]} -eq 0 ]; then
  echo "No apps selected. Exiting."
  exit 0
fi

echo ""
echo "Installing packages for: ${SELECTED[*]}"
echo ""

# --- Install packages ---
# Failures are collected, not fatal: one bad package must not hide the
# rest, and the summary + nonzero exit lets callers react.

FAILED_PKGS=()

# Official-repository packages only. Third-party packages use a dedicated,
# upstream installer below; this function never invokes an AUR helper.
install_pkg() {
  local pkg="$1"

  if pacman -Qi "$pkg" &>/dev/null; then
    echo "  $pkg: already installed."
    return 0
  fi

  echo -n "  Installing $pkg... "
  if pacman -Si "$pkg" &>/dev/null; then
    if err=$(sudo pacman -S --noconfirm --needed "$pkg" 2>&1); then
      echo "done."
    else
      echo "FAILED"
      head -5 <<<"$err"
      FAILED_PKGS+=("$pkg")
    fi
  else
    echo "FAILED (not in official Arch repositories; AUR is disabled)"
    FAILED_PKGS+=("$pkg")
  fi
}

# Upstream installers. Each is idempotent (skip-if-present) and reports via
# FAILED_PKGS like install_pkg. Non-interactive: `mise exec` everywhere —
# activation only fires at prompt time, so scripts must not rely on it.

install_herdr() {
  if [[ -x "$HOME/.local/bin/herdr" ]]; then
    echo "  herdr: already installed from the upstream installer."
    return 0
  fi

  echo -n "  Installing herdr (upstream installer)... "
  tmp=$(mktemp) || { echo "FAILED (mktemp)"; FAILED_PKGS+=("herdr"); return 0; }
  if err=$(curl -fSL -o "$tmp" https://herdr.dev/install.sh 2>&1) \
    && echo "$HERDR_INSTALL_SHA256  $tmp" | sha256sum -c - &>/dev/null \
    && HERDR_INSTALL_DIR="$HOME/.local/bin" sh "$tmp"; then
    rm -f "$tmp"
    echo "done."
  else
    echo "FAILED (download or installer checksum mismatch; re-verify HERDR_INSTALL_SHA256)"
    head -5 <<<"$err"
    rm -f "$tmp"
    FAILED_PKGS+=("herdr")
  fi
}

install_herdr_app() {
  local pkg
  for pkg in ${PKGS["herdr-app"]}; do
    install_pkg "$pkg"
  done

  if [[ -x "$HOME/.local/bin/herdr-app" ]]; then
    echo "  herdr-app: already installed."
    return 0
  fi

  echo -n "  Installing Herdr App (official installer)... "
  tmp=$(mktemp) || { echo "FAILED (mktemp)"; FAILED_PKGS+=("herdr-app"); return 0; }
  if err=$(curl -fSL -o "$tmp" https://releases.herdr.dev/app/install.sh 2>&1) \
    && echo "$HERDR_APP_INSTALL_SHA256  $tmp" | sha256sum -c - &>/dev/null \
    && sh "$tmp"; then
    rm -f "$tmp"
    echo "done."
  else
    echo "FAILED (download or installer checksum mismatch; re-verify HERDR_APP_INSTALL_SHA256)"
    head -5 <<<"$err"
    rm -f "$tmp"
    FAILED_PKGS+=("herdr-app")
  fi
}

install_zen() {
  local arch url archive install_dir launcher desktop icon
  if [[ -x "$HOME/.local/bin/zen" ]]; then
    echo "  zen-browser: already installed."
    return 0
  fi

  case "$(uname -m)" in
    x86_64) arch="x86_64" ;;
    *)
      echo "  zen-browser: no pinned upstream binary for $(uname -m)."
      FAILED_PKGS+=("zen-browser")
      return 0
      ;;
  esac

  url="https://github.com/zen-browser/desktop/releases/download/$ZEN_VERSION/zen.linux-$arch.tar.xz"
  echo -n "  Installing Zen Browser v$ZEN_VERSION (upstream binary)... "
  tmpdir=$(mktemp -d) || { echo "FAILED (mktemp)"; FAILED_PKGS+=("zen-browser"); return 0; }
  archive="$tmpdir/zen.tar.xz"
  install_dir="$HOME/.local/opt/zen/$ZEN_VERSION"
  if err=$(curl -fSL -o "$archive" "$url" 2>&1) \
    && echo "$ZEN_SHA256  $archive" | sha256sum -c - &>/dev/null \
    && tar -xJf "$archive" -C "$tmpdir" \
    && [[ -x "$tmpdir/zen/zen" ]] \
    && mkdir -p "$(dirname "$install_dir")" "$HOME/.local/bin" "$HOME/.local/share/applications" \
    && mv "$tmpdir/zen" "$install_dir"; then
    launcher="$HOME/.local/bin/zen"
    desktop="$HOME/.local/share/applications/zen.desktop"
    icon="$install_dir/browser/chrome/icons/default/default128.png"
    cat >"$launcher" <<EOF
#!/usr/bin/env bash
exec "$install_dir/zen" "\$@"
EOF
    chmod +x "$launcher"
    cat >"$desktop" <<EOF
[Desktop Entry]
Name=Zen Browser
Comment=Experience tranquillity while browsing the web
Keywords=web;browser;internet
Exec=$install_dir/zen %u
Icon=$icon
Terminal=false
StartupNotify=true
StartupWMClass=zen
Type=Application
Categories=Network;WebBrowser;
MimeType=text/html;text/xml;application/xhtml+xml;x-scheme-handler/http;x-scheme-handler/https;
EOF
    rm -rf "$tmpdir"
    echo "done."
  else
    echo "FAILED (download or checksum mismatch; re-verify ZEN_VERSION and ZEN_SHA256)"
    head -5 <<<"$err"
    rm -rf "$tmpdir"
    FAILED_PKGS+=("zen-browser")
  fi
}

install_opencode() {
  local tmp err version
  if pacman -Qi opencode-bin &>/dev/null; then
    echo "  WARNING: legacy package opencode-bin may shadow OpenCode from ~/.opencode/bin."
    echo "  Remove it with: sudo pacman -Rns opencode-bin"
  fi

  # Official installer is non-interactive with --no-modify-path. It resolves
  # the latest release and installs the native binary under ~/.opencode/bin.
  echo "  Installing/updating OpenCode to the latest official release..."
  tmp=$(mktemp) || { echo "FAILED (mktemp)"; FAILED_PKGS+=("opencode"); return 0; }
  if err=$(curl -fSL -o "$tmp" https://opencode.ai/v2/install 2>&1) \
    && bash "$tmp" --no-modify-path \
    && [[ -x "$HOME/.opencode/bin/opencode" ]] \
    && version=$("$HOME/.opencode/bin/opencode" --version 2>&1); then
    rm -f "$tmp"
    echo "  OpenCode latest installed ($version)."
  else
    rm -f "$tmp"
    echo "  FAILED to install/update OpenCode."
    head -5 <<<"${err:-Official installer did not produce a working OpenCode binary.}" >&2
    FAILED_PKGS+=("opencode")
  fi
}

install_pi() {
  local err current_version pi_bin managed_marker="$HOME/.pi/agent/install/managed-install.json"

  # Update valid managed installs with Pi's updater. Legacy npm installs are
  # passed through Pi's installer, which defaults to migrating them in a
  # non-interactive run and removes the npm install only after verification.
  if [[ -f "$managed_marker" ]] && grep -Eq '"kind"[[:space:]]*:[[:space:]]*"pi-managed-install"' "$managed_marker"; then
    pi_bin="$(command -v pi 2>/dev/null || true)"
    if [[ -n "$pi_bin" ]] && err=$("$pi_bin" update 2>&1) \
      && current_version=$("$pi_bin" --version 2>&1); then
      echo "  pi: latest managed release ready ($current_version)."
      return 0
    fi
    echo "  FAILED to update managed Pi."
    head -5 <<<"${err:-Pi command is missing or failed.}" >&2
    FAILED_PKGS+=("pi")
    return 0
  fi

  echo "  Installing or migrating Pi with the official managed installer..."
  # Pi exports these when it launches child processes; unset them so this
  # invocation cannot accidentally target the running agent's managed install.
  if err=$(curl -fsSL https://pi.dev/install.sh | env -u PI_MANAGED_INSTALL_ROOT -u PI_CODING_AGENT_DIR sh 2>&1) \
    && [[ -f "$managed_marker" ]] \
    && grep -Eq '"kind"[[:space:]]*:[[:space:]]*"pi-managed-install"' "$managed_marker" \
    && pi_bin="$(command -v pi 2>/dev/null || true)" \
    && [[ -n "$pi_bin" ]] \
    && current_version=$("$pi_bin" --version 2>&1); then
    echo "  pi: managed install ready ($current_version)."
  else
    echo "  FAILED to install Pi with the official managed installer."
    head -5 <<<"${err:-Installer did not create a working managed Pi installation.}" >&2
    FAILED_PKGS+=("pi")
  fi
}

install_npm_agent() {
  local app="$1" package="$2" binary="$3" version="$4" err
  if (cd "$REPO_DIR" && mise exec -- "$binary" --version 2>&1 | grep -Fq "$version"); then
    echo "  $app: already installed at v$version."
    return 0
  fi

  echo -n "  Installing $app v$version (npm -g)... "
  if err=$(cd "$REPO_DIR" && mise exec -- npm install -g "$package@$version" 2>&1) \
    && (cd "$REPO_DIR" && mise exec -- "$binary" --version 2>&1 | grep -Fq "$version"); then
    echo "done."
  else
    echo "FAILED"
    head -5 <<<"$err"
    FAILED_PKGS+=("$app")
  fi
}

install_zed() {
  if command -v zed &>/dev/null; then
    echo "  zed: already installed."
    return 0
  fi

  echo -n "  Installing zed (official install script)... "
  tmp=$(mktemp) || { echo "FAILED (mktemp)"; FAILED_PKGS+=("zed"); return 0; }
  if err=$(curl -fSL -o "$tmp" https://zed.dev/install.sh 2>&1); then
    if echo "$ZED_INSTALL_SHA256  $tmp" | sha256sum -c - &>/dev/null; then
      if err=$(sh "$tmp" 2>&1); then
        rm -f "$tmp"
        echo "done."
      else
        rm -f "$tmp"
        echo "FAILED"
        head -5 <<<"$err"
        FAILED_PKGS+=("zed")
      fi
    else
      rm -f "$tmp"
      echo "FAILED (install script hash mismatch — zed.dev/install.sh changed upstream; update ZED_INSTALL_SHA256)"
      FAILED_PKGS+=("zed")
    fi
  else
    rm -f "$tmp"
    echo "FAILED"
    head -5 <<<"$err"
    FAILED_PKGS+=("zed")
  fi
}

# Pinned payloads; OpenCode and Pi deliberately follow their official latest
# installers when selected.
# ZED_INSTALL_SHA256: https://zed.dev/install.sh fetched 2026-10-03. Pins the
#   installer logic; the script itself tracks Zed stable (Zed publishes no
#   versioned checksums for the script path) — accepted residual risk.
# HERDR_INSTALL_SHA256 pins the upstream installer script; the installer then
# verifies the downloaded binary against Herdr's release manifest.
# HERDR_APP_INSTALL_SHA256 pins Herdr App's official installer script. That
# installer verifies the app archive against the official latest.json manifest.
# CODEX_VERSION pins the official npm package for Codex. Pi uses its official
# managed installer, which pins its dependency tree and updates via `pi update`.
# ZEN_VERSION + ZEN_SHA256 pin the official x86_64 release asset.
CODEX_VERSION="0.171.0"
ZED_INSTALL_SHA256="c42e96c9e3da1fae61ac11b0922ad033e8fcac3c34b44303805ad3796081b502"
HERDR_INSTALL_SHA256="bf83668c944cff30b3365eee5a4fe15ff61a4b749ab0c73b98e7a203f70893dd"
HERDR_APP_INSTALL_SHA256="b636d66cf54eb42e16e47fb2be419a9ff2ded0dc1ecc3db46fb2cc193dda92c2"
ZEN_VERSION="1.24b"
ZEN_SHA256="323f2682e73e38247a51fbcc75e5628ed2bb9b404db00cf9cf16af329a916fae"
for app in "${SELECTED[@]}"; do
  case "$app" in
    opencode) install_opencode; continue ;;
    herdr-app) install_herdr_app; continue ;;
    codex) install_npm_agent "codex" "@openai/codex" "codex" "$CODEX_VERSION"; continue ;;
    pi) install_pi; continue ;;
    zed)
      for pkg in ${PKGS[zed]}; do
        install_pkg "$pkg"
      done
      install_zed
      continue
      ;;
    herdr) install_herdr; continue ;;
  esac

  pkgs="${PKGS[$app]:-}"

  if [ -z "$pkgs" ]; then
    echo "  $app: config-only, no package to install."
    continue
  fi

  for pkg in $pkgs; do
    install_pkg "$pkg"
  done

  if [[ "$app" == "runtime" ]]; then
    install_zen
  fi
done

echo ""
if [ ${#FAILED_PKGS[@]} -gt 0 ]; then
  echo "Failed packages: ${FAILED_PKGS[*]}" >&2
  echo "Fix the failures above, then re-run ./install.sh (installed packages are skipped)."
  exit 1
fi
echo "All done!"
echo ""
echo "Next step: run ./config-install.sh to deploy config files."
