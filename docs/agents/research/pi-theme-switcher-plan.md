# Pi theme-switcher integration

## Status

Implemented in the repository and synced to `~/.config/kmdot/`, but **not enabled in the live Pi config**. The switcher integration is opt-in at use time: when a configured Pi user runs the kmDot theme switcher, the hook installs/selects the corresponding `kmdot-*` theme. The live Pi setting remains `system` until the user chooses to switch themes.

Pi's built-in `system` theme remains the default and automatically adapts to the terminal. The kmDot themes are separate user themes with names `kmdot-catppuccin`, `kmdot-everforest`, `kmdot-nord`, and `kmdot-tokyonight`; these names avoid replacing pre-existing user themes named after the palettes.

## Pi theming model

Pi's first-party [Themes documentation](https://docs.pi.dev/latest/themes) confirms its TUI color behavior and theme-resource contract. `system` derives colors from terminal-reported background and ANSI colors. Custom themes are JSON resources in `<agent-dir>/themes/<name>.json` (default `~/.pi/agent`). The schema requires `name` and `colors`; optional documented fields include `appearance`, `vars`, and HTML `export` colors. Pi's schema is <https://pi.dev/schemas/theme.schema.json>.

Pi stores selection in the `theme` setting. `/settings` selects a theme, and `pi --use-theme` overrides the initial theme for one invocation without changing saved settings. Pi hot-reloads edits to the active user theme file; changing the saved selection from outside a running Pi process does not switch that process. Use `/settings` to switch an active session.

## Color-design rules

Pi's roles are not interchangeable foreground swatches: `toolSuccessBg`, `toolErrorBg`, `toolPendingBg`, `userMessageBg`, and the other `*Bg` roles are **backgrounds**. The previous palette attempt assigned bright success/error foreground colors to these background roles, producing glaring panels (as seen in the user's screenshot). The new palettes use deliberately dark tinted surfaces and separate readable foreground colors.

- Source hues come from the corresponding existing kmDot palettes; Pi-specific foreground/background pairings are designed separately rather than copied role-for-role from another app.
- All text-role colors are explicit opaque hex values and are checked against the terminal/base surface and every Pi panel surface. The validation requires at least 4.5:1 WCAG contrast for text and dark luminance for all panel backgrounds.
- `scripts/validate-pi-themes.mjs` runs the deterministic contrast and role-completeness checks.
- Existing files such as `~/.pi/agent/themes/catppuccin.json` are user-owned and are not overwritten: kmDot installs under the `kmdot-*` names.

## Repo integration

- Sources: `themes/{catppuccin,everforest,nord,tokyonight}/pi.json`.
- Hook: `theme-switcher/hooks/pi.sh`, sourced from `theme-switcher/main.sh`.
- `sync/theme-switcher.sh` deploys the hook and theme files to `~/.config/kmdot/`.
- For an existing Pi agent directory with settings, the hook copies only the selected `kmdot-*` theme and updates only the top-level `theme` setting. It preserves other themes, settings, and settings-file permissions. Missing Pi configuration is skipped; invalid themes and malformed settings fail without corrupting settings.
- The hook honors `PI_CODING_AGENT_DIR`; otherwise it uses `~/.pi/agent`.

## Validation and deployment state

- Each theme loaded through Pi 1.7's actual interactive startup benchmark in a disposable agent directory using `--use-theme kmdot-<name>`, without theme diagnostics.
- Contrast validator passed for all four palettes; minimum text-role contrast across all panel backgrounds ranges from 4.91:1 to 5.15:1.
- Temporary-HOME hook checks covered all four switches, preservation of unrelated settings and a pre-existing same-name user theme, custom agent directory paths containing spaces, settings permissions, absent Pi configuration, invalid theme names, and malformed settings.
- `bash -n`, JSON parsing, executable-bit checks, and `git diff --check` pass.
- The switcher and theme files are synced under `~/.config/kmdot/`. The live Pi setting remains `system`; no files under `~/.pi/agent` were changed during implementation.

## Primary references

- Pi first-party Themes guide: <https://docs.pi.dev/latest/themes>.
- Pi first-party theme JSON schema: <https://pi.dev/schemas/theme.schema.json>.
- Pi source repository: <https://github.com/earendil-works/pi/tree/main/packages/coding-agent>.
- Installed Pi 1.7 docs, schema validator, and theme loader under `~/.pi/agent/install/releases/1.7.0/`.
