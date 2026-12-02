# Pi theme-switcher integration plan

## Status

Research-backed implementation plan. This repository already has local Pi theme JSON files under `~/.pi/agent/themes/` (four themes), but they are not tracked in kmDot and are not connected to `theme-switcher/main.sh`.

## Pi theming model

Pi's first-party [Themes documentation](https://docs.pi.dev/latest/themes) confirms its TUI's color behavior and theme-resource contract. The default `system` theme derives colors from terminal-reported background and ANSI colors. Custom themes are named JSON resources in `<agent-dir>/themes/<name>.json` (default agent directory: `~/.pi/agent`). They have required `name` and `colors`, optional `appearance`, reusable `vars`, and optional HTML `export` colors; only documented fields and color tokens are accepted. Pi's schema is <https://pi.dev/schemas/theme.schema.json>.

Pi stores selection in the `theme` setting. A selected theme can be a single name or `light/dark`, where the first name is used for light terminal appearance and the second for dark. Theme names cannot contain `/`, and `system` is reserved. `/settings` selects a theme; `pi --use-theme` overrides the initial theme for one invocation without changing saved settings. Pi hot-reloads the active user theme only when it changes in the agent themes directory; after adding/changing a theme from another source, use `/reload`.

The workstation has four existing Pi JSON theme files at `/home/kedarmd/.pi/agent/themes/{catppuccin,everforest,nord,tokyonight}.json`. They are machine-local examples, not kmDot source of truth and are not connected to `theme-switcher/main.sh`.

## Repo integration conventions

- Theme source files belong in `themes/<theme>/` and hooks live in `theme-switcher/hooks/`.
- `theme-switcher/main.sh` sources each hook with the selected theme.
- Theme switching updates app configuration through the hook; optional apps skip cleanly if they are not installed/configured.
- `sync/theme-switcher.sh` deploys `themes/` and `theme-switcher/` to `~/.config/kmdot/`.
- Pi itself is installed through the official managed installer (`https://pi.dev/install.sh`), and its user data lives under `~/.pi/agent`, outside the repo-managed config deployment. The installer pins dependencies and updates via `pi update`; kmDot exposes this as `./install.sh --update-pi`. Never use a sync script to overwrite Pi's whole user directory.

## Proposed implementation

1. **Check installed-version compatibility.** Compare the installed managed Pi version's source/schema to the current docs, particularly hot reload and accepted roles, and avoid relying on features newer than the managed install.
2. **Add four tracked theme files.** Add `themes/{catppuccin,everforest,nord,tokyonight}/pi.json`. Preserve the complete Pi semantic role set and `export` colors, with palettes mapped consistently from each theme's existing sources. Ensure correct `appearance`, stable `name` values, valid JSON, and contrast/readability. Avoid copying the workstation's live files blindly: review all four values against the corresponding theme assets and Pi schema.
3. **Add a Pi theme hook.** Create `theme-switcher/hooks/pi.sh`. Treat Pi as opt-in: if `~/.pi/agent` or its settings file is absent, print a skip message and `return 0`. For configured Pi, install the selected JSON as `~/.pi/agent/themes/<name>.json`, preserving unrelated themes. Update only the top-level `theme` setting to the selected name using a safe JSON tool/atomic replacement; preserve all unrelated settings. Pi documents hot reload for active user themes, so writing the new active theme file should update running sessions; test this against pinned `0.73.1`. Adding a theme file through the hook does not require `/reload` if the file is already in place before selection; the documented `/reload` is for changes from another source.
4. **Wire into the switcher.** Source `hooks/pi.sh` from `theme-switcher/main.sh`. Validate missing theme source before modifying the Pi theme directory, and ensure a Pi-only failure does not leave temp files or corrupt settings. Keep behavior consistent with the other opt-in hooks.
5. **Deploy lifecycle.** `sync/theme-switcher.sh` already deploys all theme files and hooks, so no dedicated Pi sync script should be needed. Check `config-uninstall.sh` implications only if adding any Pi-owned files to an install/sync lifecycle; do not delete Pi's agent data during uninstall.
6. **Validate.** Run JSON parsing and schema validation for all four `pi.json` files; shell syntax-check the hook; test hook behavior in a temporary HOME with existing and absent Pi configs, preservation of unrelated settings/themes, repeated switches, and invalid theme input. Review the resulting diff and verify no live `~/.pi` files were edited during implementation.

## Palette mapping considerations

Pi exposes more roles than a simple editor theme name: base text, muted/dim text, borders, selection, user/custom messages, tool states, Markdown roles, syntax roles, thinking levels, and export backgrounds. Derive each role from an intentional palette role rather than assigning one accent everywhere. Keep errors/destructive removals red, success/additions green, warnings yellow, and preserve readable foreground/background pairings. The current workstation's Catppuccin theme is a useful mapping reference, but each theme should be mapped from its own palette: Catppuccin Mocha, Everforest Dark, Nord, and Tokyo Night.

## Primary references and evidence

- Pi first-party Themes guide: <https://docs.pi.dev/latest/themes> (terminal-driven `system` behavior; theme settings and light/dark pairs; custom theme JSON format, search path, hot reload, and `/reload`).
- Pi first-party theme JSON schema: <https://pi.dev/schemas/theme.schema.json> (the exact field/role contract; validate files against this schema).
- Pi source repository: <https://github.com/earendil-works/pi/tree/main/packages/coding-agent> (docs link to built-in themes here; compare current docs to installed Pi behavior before implementation).
- Local installed Pi theme examples: `/home/kedarmd/.pi/agent/themes/{catppuccin,everforest,nord,tokyonight}.json` (machine-local inspection only; not repository-managed).
- Pi installation/version source: official [Quickstart](https://docs.pi.dev/latest/quickstart) says the managed installers pin dependencies and update with `pi update`; this repo invokes the official Linux installer and provides `./install.sh --update-pi`.
- Repository theme-switcher conventions: `theme-switcher/main.sh`, `theme-switcher/hooks/opencode.sh`, `theme-switcher/hooks/zed.sh`, and `sync/theme-switcher.sh`.

## Research note

The web fetch service could not retrieve this URL, but the official page was accessible with `curl`; the model and behavior above are based on that first-party documentation. The remaining research check is compatibility with the repository's pinned `0.73.1` package, not uncertainty about the current documented contract.
