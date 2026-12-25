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
- **Solid and semantic.** Use `Colors` and `Tokens` roles only. No one-off
  colors, no transparency, glass, or blur. Fonts stay `Tokens.fontUi` /
  `Tokens.fontGlyph`.
- **Tight inside groups, generous between them.** Related pairs sit close;
  distinct groups get clear negative space. Never pad without a content or
  alignment reason.
- **Respect motion.** Animations use `Tokens.motion*` and honor
  `Tokens.reducedMotion`.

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

Selection is tonal: the selected row takes `surface_high` and keeps `Colors.text`.
Reserve `primary` / `primary_container` for the single main action, progress, and
keyboard focus rings — not for list selection.

## Shape, borders, spacing

| Element | Radius |
|---|---|
| Card / popup / launcher | 20 |
| Panels, wells, rows | 12–14 |
| Controls and action buttons | 8 |
| Pills | only for a grouped choice or mode |

- Borders are 1px hairlines (`Tokens.surfaceBorderWidth`) in `outline_variant`;
  dividers use `Colors.divider`. The earlier 1.5px borders and 32px card radius
  of the Kcast-only defaults are retired.
- Tabs in a group share height and width; selecting one must not change
  geometry.
- A dropdown or menu overlays its parent on its own `surface_high` surface with
  a hairline; the parent never resizes or reflows.

## Form matches function

Choose the layout from the job, not from a generic list.

- **Tiles** — a small fixed set of immediate actions (system actions, quick
  toggles). A grid of equal tiles; toggles show state by tonal fill/indicator.
- **Focal-value card** — one number matters (battery %, volume). Make it the
  dominant figure; secondary facts are small and right-aligned.
- **Header-toggle rows** — a master switch lives in the popup header beside the
  title, not in a separate banner or footer. Refresh/add are compact icon
  actions.
- **Progressive disclosure** — show the common path; tuck secondary devices,
  history, or advanced options behind an explicit expander. Opening one does not
  reflow its neighbors.
- **Two-pane preview** — a searchable history (clipboard) uses a list on the
  left, grouped by day (`Today` / `Yesterday` / `Earlier`) and a `surface_alt`
  preview well on the right that follows the selection. Group headers appear
  only while browsing; a ranked search result is flat. Launchers enable this with
  `previewPane`, `previewPaneWidth`, `cardWidth` and `sectionRole` on
  `LauncherBase`.
- **Quiet lock** — the lock screen is the wallpaper, a clock, one password
  field, and edge power actions; no boxed dialog or decorative motion.

## Control states and affordances

- Active, hovered, focused, disabled, and pressed are distinct. Hover is a tonal
  fill only; the ring is for keyboard focus. Selection persists while another
  item is hovered (hover ≠ selected).
- Disabled controls look and behave disabled; a disabled slider keeps no vivid
  fill or pointer affordance.
- A trailing chevron means the row opens another view; use a checkmark or status
  text for selected/connected state; omit decorative chevrons on direct actions.
- Preserve keyboard navigation (arrows, Tab, Enter, Escape) alongside pointer
  behavior, and keep loading, empty, busy, and error states.
- Launcher footers show only the key hints that apply to the current surface;
  the destination name is not repeated there.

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
