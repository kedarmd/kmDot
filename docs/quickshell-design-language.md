# Quickshell design language

Use this guide when creating, restyling, or reviewing a Quickshell launcher,
popup, dropdown, or control. The standard is **functional minimalism**: every
element earns its place, depth comes from tonal surfaces and spacing rather than
effects, and each surface's layout follows what it does. The oma-cast launcher
imported into kmDot remains the reference for interaction and typography; where
this guide differs from the vendored launcher defaults, this guide wins for
kmDot-owned surfaces (see [`launcher/UPSTREAM.md`](../config/quickshell/launcher/UPSTREAM.md)
for provenance and the integration boundary).

## Principles

- **One fact, stated once.** Do not repeat state in a title, a subtitle, a badge,
  and a footer. Remove filler copy ("Until your next recharge"), hints that
  restate a visible control, and status prose that duplicates an indicator.
  Empty subtitles collapse (`ListCard`, `SettingToggleRow`, launcher rows).
- **Theme-driven surfaces.** Use `Colors` and `Tokens` roles. Apply translucency
  through `Glass` to backgrounds only, never to a container's contents.
  Fonts stay `Tokens.fontUi` / `Tokens.fontGlyph`.
- **Tight inside groups, generous between them.** Related pairs sit close;
  distinct groups get clear negative space. Never pad without a content or
  alignment reason.
- **Respect motion.** Animations use `Tokens.motion*` and honor
  `Tokens.reducedMotion`.

## Transparency

Appearance (Super+T → Tab) switches between glass and opaque surfaces. `Glass.qml`
owns the persisted setting and maps `bar`, `launcher`, `panel`, `well` and `edge`
to theme colors. Use those roles instead of local alpha values. Keep text,
selection, focus and status colors readable in both modes.

Reuse `PopupBase` or `LauncherBase`. A new standalone `GlassWindow` should set
`glassCard` to the visible rectangle, or `glassRegion` for a custom shape.
Never blur the fullscreen input layer. Place `CardShadow` immediately before its
target when needed. The lock and unlock covers must always conceal the desktop.

## Tonal ladder

Elevation is the ascending ladder
`base ≤ surface < surface_alt < surface_high < surface_highest`. Pick the role by
nesting depth, not by taste:

| Role | Use |
|---|---|
| `base` | Wallpaper-level backdrops and theme previews |
| `surface` | Card / popup / launcher body (the default `PopupBase` and launcher card) |
| `surface_alt` | Rows, wells, inset panes (e.g. the clipboard preview) placed on a card |
| `surface_high` | Selected row, hovered control, raised overlays and menus |
| `surface_highest` | Selected entry inside a raised menu; the top of the ladder |

Selection is tonal: the selected row takes `surface_high` with a quiet `1px`
`outline_variant` hairline (and keeps `Colors.text`, tinting its leading glyph
`primary` and setting title weight `DemiBold`). Inside dashboard launchers (e.g.
`SystemMonitorLauncher`), avoid triple-nested borders: use borderless
`surface_alt` wells with recessed `surface` inner chips and tracks. Reserve
`primary` / `primary_container` for the single main action, progress, and
accent states — not loud wireframe focus boxes.

The embedded launcher (`config/quickshell/launcher/plugin/`) follows the same
ladder via `compat/Color.qml` and `ui/LauncherWindow.qml`:
`menu.background` → `surface`, `elevatedBackground` / `selectedBackground` →
`surface_high`, `selectedText` → `text`, `border` → `1px` `outline_variant`.

## Shape, borders, spacing

| Element | Radius |
|---|---|
| Card / popup / launcher | 20 |
| Panels, wells, rows | 12–14 |
| Controls and action buttons | 8 |
| Pills | only for a grouped choice or mode |

- Borders are 1px hairlines (`Tokens.surfaceBorderWidth`) in `outline_variant`;
  launcher header/footer dividers use `Colors.divider` at reduced opacity
  (`0.6`) so they separate quietly instead of boxing content in. The earlier
  1.5px borders and 32px card radius of the Kcast-only defaults are retired.
- Tabs in a group share height and width; selecting one must not change
  geometry.
- A dropdown or menu overlays its parent on its own `surface_high` surface with
  a hairline; the parent never resizes or reflows.

## Form matches function

Choose the layout from the job, not from a generic list.

- **Tiles & bento cards** — a small fixed set of immediate actions (`SystemLauncher`,
  `BarMorePopup` / `Extras`). Keep the standard `PopupBase` card wrapper for
  consistency; arrange tiles inside it (e.g. `SystemLauncher` uses a 2×2 grid
  for `Lock`, `Suspend`, `Log out`, `Restart` plus a full-height separated
  `Shut down` tile with an `error` corner dot and destructive accent on
  focus/hover). Borrow layout *structure* from inspiration, never unrelated
  options. Every bar dropdown keeps its `PopupHeader` and `×` close button; when
  an odd number of tiles sits in a 2-column grid, span the final tile full width
  to avoid an orphan slot.
- **Focal-value card** — one number matters (`BatteryPopup`, volume). Make it
  the dominant figure with right-aligned secondary metadata. Avoid redundant
  dual indicators: `BatteryPopup` drops the progress bar and shows a single 12h
  charge chart inside a borderless `surface_alt` well (`0%`/`50%`/`100%`
  hairlines, soft gradient area fill, ringed terminal dot, `12h ago` / `now`).
- **Header-toggle rows** — a master switch lives in the popup header beside the
  title, not in a separate banner or footer. Refresh/add are compact icon
  actions.
- **Progressive disclosure** — show the common path; tuck secondary devices,
  history, or advanced options behind an explicit expander. Opening one does not
  reflow its neighbors.
- **Two-pane preview** — a searchable history (`ClipboardLauncher`) uses a list
  on the left, grouped by day (`Today` / `Yesterday` / `Earlier`) and a
  `surface_alt` preview well on the right that follows the selection. Group
  headers appear only while browsing; a ranked search result is flat. Every row
  in `CastLauncherView` uses a shared `36×36` leading slot so text glyphs and
  image thumbnails align on the exact same vertical column. Launchers enable
  two-pane layout with `previewPane`, `previewPaneWidth`, `cardWidth` and
  `sectionRole` on `LauncherBase`.
- **Quiet lock & login** — `LockScreenSurface` and the SDDM greeter
  (`config/sddm/themes/kmd-quickshell/Main.qml`) share the same unboxed layout
  over the wallpaper/scrim: a bare `36×36` `KMD.` mark colored with theme
  `primary` / `primary_alt` (no badge/box), an explicit 12-hour clock
  (`getHours() % 12 || 12` with separate `AM`/`PM` — never Qt `"h:mm"` without
  `AP` in the same format string), date, one hairline password field, and quiet
  edge power/picker controls.

## Control states and affordances

- Active, hovered, focused, disabled, and pressed are distinct. Hover is a tonal
  fill only; the ring is for keyboard focus. Selection persists while another
  item is hovered (hover ≠ selected).
- Disabled controls look and behave disabled; a disabled slider keeps no vivid
  fill or pointer affordance.
- A trailing chevron means the row opens another view; use a checkmark or status
  text for selected/connected state; omit decorative chevrons on direct actions.
- Keep symbolic icons in one glyph family (`nerdicons.js`, Material Design
  Icons) so stroke weight stays uniform across surfaces. For example, all Wi-Fi
  icons (bar, dropdown header, launcher `Refresh networks`, rows, and off state)
  use the `md-wifi_strength_*` wedge family (`0xF0928`, `0xF0925`, `0xF091F`,
  `0xF092E`).
- Preserve keyboard navigation (arrows, Tab, Enter, Escape) alongside pointer
  behavior, and keep loading, empty, busy, and error states.
- Launcher footers show only the key hints that apply to the current surface;
  the destination name is not repeated there.
- Keep `KeyHint` keycaps comfortably inset from selected row edges (`16px`
  right margin when no status indicator follows).

## Sync & theme verification

- `sync/quickshell.sh` swaps the config directory without restarting the running
  shell — restart `quickshell` after QML edits to verify live.
- `theme-switcher` reads from `~/.config/kmdot/themes/`. Whenever
  `themes/*/quickshell.conf` or `theme-switcher/hooks/*` changes, run
  `./sync/theme-switcher.sh` before switching themes.
- SDDM changes in `config/sddm/` require `./sync/sddm.sh` (uses `sudo`).

## Review before finishing

1. Compare surface, type, spacing, and control shape with nearby approved
   panels; confirm the tonal ladder is respected at every nesting level.
2. Cut redundancy: any text that repeats something already visible goes.
3. Check every tab, button, dropdown option, row, slider, and disabled state;
   selected styling stays visible when another option is hovered.
4. Open dropdowns and expanded content and confirm parent geometry stays fixed.
5. Inspect a live rendering at the intended display size and scale when
   available, in all four themes.
6. Reuse shared components; fix the shared component when a correction applies
   across panels.

## Known gaps

`AGENTS.md` and theme files reference `docs/quickshell-theme-audit.md`, which is
not present in this checkout. Until it is restored, the role mapping above and
`theme-switcher/quickshell.roles` are the authoritative references.
