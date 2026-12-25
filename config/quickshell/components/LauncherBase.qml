import QtQuick
import Quickshell
import Quickshell.Io
import qs
import "./launchermatch.js" as Match

// Generic single-pane picker. One instance per launcher; subclasses configure
// sockName/title/items and override filterAndSort()/refreshItems() and handle activated().
Item {
  id: root

  // ---- configuration ----
  property string sockName: "kmdot-launcher"
  // Migrate one launcher at a time; the legacy presentation remains the default
  // until each launcher has been reviewed. Both views use this same controller.
  readonly property var viewInput: castView.inputItem
  readonly property var viewList: castView.listItem
  readonly property var viewNav: castView.navItem
  property string title: "Search"
  property string searchPlaceholder: ""
  // Compact destination title. The search placeholder remains `title`.
  property string headerTitle: ""
  property string resultsLabel: ""
  property string listStatusText: ""
  property string listErrorText: ""
  property string listStatusActionText: ""
  property string listStatusActionGlyph: ""
  property real listStatusActionWidth: 0
  property var headerActionOptions: []
  property string headerActionValue: ""
  property string headerMenuLabel: ""
  property bool headerMenuOpen: false
  property Component listToolbar: null
  // Optional full-width content surface for launcher dashboards that do not
  // fit the picker/list interaction model.
  property Component bodyContent: null
  property bool toolbarBeforeSearch: false
  property real cardHeight: 608
  property real cardWidth: 680
  // Optional right-hand preview pane (two-pane layout); reads root.selectedItem.
  property Component previewPane: null
  property real previewPaneWidth: 280
  property real listTopMargin: 16
  property bool themePreview: false
  // Optional palette for a live theme preview; defaults to the active shell palette.
  property var themePreviewPalette: null
  // Title row shown in the search bar's slot when searchEnabled is false
  // (e.g. "History"). Empty = no header row.
  property string headerText: ""
  property string headerGlyph: ""
  property var items: []
  // Optional list sections: when a role name is set, results exposing that role
  // render a small group label above their first row (e.g. AppLauncher's
  // FREQUENT / ALL APPS). Empty = no sections (default; also the height-0
  // section delegate below covers the "empty role" interpretation).
  property string sectionRole: ""
  property string footerHint: "\u2191\u2193 navigate \u00b7 \u23ce select"
  property string primaryActionText: "Open"
  property bool metaAsKeys: false
  property string closeHint: "esc  Close"
  property bool countShown: false
  property string countNoun: "item"
  property bool deactivatable: true
  // If false, activate() keeps the launcher open and the subclass closes it itself
  // (needed when an item opens a prompt instead of closing — e.g. wifi passwords).
  property bool closeOnActivate: true
  // While the pool is being (re)built, show a spinner + loadingText instead of the
  // emptyText ("No matches"). Subclasses set `loading` true in refreshItems() and
  // false once the pool is ready (e.g. wifi scan in flight).
  property bool loading: false
  property string loadingText: "Loading\u2026"
  property string emptyText: "No matches"
  property string emptyIconName: "search"
  // Optional right-aligned footer pill (a state indicator + action, e.g. wifi on/off).
  // Rendered only when footerActionText is non-empty; Tab triggers footerActionClicked().
  property string footerActionText: ""
  property string footerActionGlyph: ""
  property bool footerActionActive: false
  property bool footerActionVisible: true
  // Keyboard hints for custom bodyContent surfaces that use the footer's
  // action layout (e.g. navigate and stop a selected process).
  property var bodyFooterActions: []
  // Prompt (password) mode: turns the search input into a masked field and swaps
  // the results list for a centered prompt. Used for e.g. wifi connection passwords.
  property bool promptMode: false
  property bool promptPassword: true
  property string promptTitle: "Enter value"
  property string promptError: ""
  property string promptHint: "\u23ce submit \u00b7 esc cancel"

  signal promptSubmitted(string text)
  signal detailBackRequested()
  signal detailAcceptRequested()

  // Shell scope that owns the launcher instances (set from shell.qml).
  // Used for the activeLauncher coordinator and cross-launcher navigation
  // (Scope does NOT parent its children, so root.parent is null).
  property var scope: null

  // ---- state ----
  property bool opened: false
  readonly property bool presentationVisible: presentation.presented
  property SurfacePresentation presentation: SurfacePresentation { opened: root.opened }
  property string query: ""
  property var pool: root.items
  property var results: []
  property int selectedIndex: 0
  property bool resultPageTransitionActive: false
  property real resultPageOffset: 0
  readonly property int resultCount: root.results.length
  readonly property var selectedItem: root.results.length > 0
    && root.selectedIndex >= 0 && root.selectedIndex < root.results.length
    ? root.results[root.selectedIndex].item : null

  readonly property string sockPath: {
    const rt = Quickshell.env("XDG_RUNTIME_DIR")
    return (rt ? rt : "/tmp") + "/" + root.sockName + ".sock"
  }

  signal activated(var item)
  signal footerActionClicked()
  signal listStatusActionClicked()
  signal headerActionSelected(string value)
  signal itemAction(var action, var item)
  // Optional per-item modifier chords (e.g. Ctrl+R retry): each entry is
  // { key: int, ctrl: bool, hint: string }. A chord match on the search input
  // emits itemAction(action, selectedItem); hints are appended to the footer.
  // Bare keys must stay reserved for typing — chords only.
  property var itemActions: []
  // When false the search bar collapses and keyboard focus moves to an invisible
  // nav Item (up/down/page/enter/esc/tab + chords). Only that surface honors
  // bareKeyActions — the search input never consumes bare keys.
  property bool searchEnabled: true
  property bool detailMode: false
  property Component detailContent: null
  // Bare (modifier-less) key actions for the no-search surface, e.g. Delete on
  // a list view. Entries: { key, hint }; hints are appended to the footer.
  property var bareKeyActions: []
  // Optional callbacks for bare keys on searchless launchers. These are
  // controller actions rather than selected-item actions (e.g. `/` to search).
  property var bareKeyCallbacks: []
  // Searchless launcher can opt into clearing a typed query before Escape closes.
  property bool clearQueryOnEscape: false
  // Optional subclass Escape behavior; return true when the key was handled.
  property var escapeKeyHandler: null
  // Optional arrow-key handling for search-driven custom content (e.g. an
  // inline scrollable result area instead of the launcher's ordinary list).
  property var searchNavigationHandler: null
  // Optional custom keys for a search-driven surface (e.g. process actions).
  property var searchKeyHandler: null

  readonly property string fullFooterHint: {
    const parts = [root.footerHint]
    for (const i in root.itemActions) parts.push(root.itemActions[i].hint || "")
    for (const i in root.bareKeyActions) parts.push(root.bareKeyActions[i].hint || "")
    return parts.filter(p => p !== "").join(" \u00b7 ")
  }

  onQueryChanged: root.recompute()
  onPoolChanged: root.recompute()
  onOpenedChanged: {
    if (root.opened) {
      focusTimer.start()
    }
    root.onOpenedChange()
  }
  NumberAnimation {
    id: resultsChromeSlide
    target: root
    property: "resultPageOffset"
    to: 0
    duration: Tokens.motionEmphasized
    easing.type: Tokens.motionEasing
    onFinished: root.resultPageTransitionActive = false
  }
  // Mode flips (e.g. Models ↔ History) swap the focus target.
  onSearchEnabledChanged: if (root.opened) focusTimer.restart()

  // ---- item accessors (menu items vs DesktopEntry apps) ----
  function itemLabel(item) { return item.label || item.name || "" }
  function itemSubtitle(item) { return item.subtitle || item.genericName || item.comment || "" }
  function itemGlyph(item) { return item.glyph || "" }
  function itemIcon(item) { return item.icon || "" }
  // Row title seam: defaults to itemLabel so subclasses can compose breadcrumbs
  // (e.g. "Section → Item") for nested search results without touching scoring.
  function itemTitle(item) { return root.itemLabel(item) }
  // Row-local extras (all default no-ops so existing launchers render unchanged):
  // statusGlyph = right-edge glyph (✓ selected, ▶/⏸ playback, spinner);
  // subtitleLive = subtitle override that may tick live (playback/retry state);
  // progress = 0..1 fill along the row's bottom edge;
  // body = optional third line under the subtitle (row grows taller only when set).
  function itemStatusGlyph(item) { return item.statusGlyph || "" }
  function itemMeta(item) { return item.meta || "" }
  function itemSwatches(item) { return item.swatches || [] }
  function itemSubtitleLive(item) { return root.itemSubtitle(item) }
  function itemProgress(item) { return item.progress || 0 }
  function itemBody(item) { return item.body || "" }
  function itemSection(item) { return root.sectionRole && item[root.sectionRole] ? String(item[root.sectionRole]) : "" }

  function themePreviewColor(role) {
    if (!root.themePreview) return Colors[role]
    const palette = root.themePreviewPalette
    return palette ? palette[role] : "transparent"
  }

  function themePreviewCardColor() { return root.themePreviewColor("surface_high") }
  function themePreviewBarColor() { return root.themePreviewColor("surface") }

  function tryItemAction(event) {
    if (root.promptMode) return false
    const ctrl = (event.modifiers & Qt.ControlModifier) !== 0
    for (const i in root.itemActions) {
      const a = root.itemActions[i]
      if (a.key === event.key && !!a.ctrl === ctrl) {
        if (root.results.length === 0 || root.selectedIndex < 0
            || root.selectedIndex >= root.results.length) return false
        root.itemAction(a, root.results[root.selectedIndex].item)
        return true
      }
    }
    return false
  }

  // Keyboard handler for the no-search nav surface: bareKeyActions match
  // modifier-less presses; itemActions chords still work here.
  function tryNavItemAction(event) {
    for (const i in root.bareKeyCallbacks) {
      const action = root.bareKeyCallbacks[i]
      if (action.key === event.key && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
        action.run()
        return true
      }
    }
    const ctrl = (event.modifiers & Qt.ControlModifier) !== 0
    const selected = root.results.length > 0 && root.selectedIndex >= 0
      && root.selectedIndex < root.results.length
      ? root.results[root.selectedIndex].item : null
    for (const i in root.bareKeyActions) {
      const a = root.bareKeyActions[i]
      if (!ctrl && a.key === event.key) {
        if (!selected) return false
        root.itemAction(a, selected)
        return true
      }
    }
    for (const i in root.itemActions) {
      const a = root.itemActions[i]
      if (a.key === event.key && !!a.ctrl === ctrl) {
        if (!selected) return false
        root.itemAction(a, selected)
        return true
      }
    }
    return false
  }

  // ---- matcher helpers ----
  function toStr(v) { return Match.toStr(v) }
  function fieldScore(field, q) { return Match.fieldScore(field, q) }
  function matchScore(item, p) { return Match.matchScore(item, p) }
  function filterAndSort(items, q) { return Match.filterAndSort(items, q, root.matchScore) }

  Component.onCompleted: {
    if (root.scope && root.scope.registerSurface) root.scope.registerSurface(root)
  }

  // ---- lifecycle ----
  // Subclasses override to (re)build root.pool on each open (dynamic lists, e.g. wifi/themes).
  function refreshItems() {}

  // Called on every open/close (opened property changes) so subclasses can tie
  // work to visibility (e.g. bluetooth discovery). Subclasses must NOT re-declare
  // onOpenedChanged — that would shadow the base's focus-timer handler.
  function onOpenedChange() {}

  function recompute() {
    const q = root.query.trim()
    const filtered = root.filterAndSort(root.pool, q)
    root.results = filtered
    if (root.selectedIndex >= filtered.length) root.selectedIndex = 0
    if (filtered.length > 0 && root.viewList) root.viewList.positionViewAtIndex(root.selectedIndex, ListView.Contain)
  }

  function animateResultsPage(direction) {
    if (!root.viewList || root.viewList.width <= 0) return
    if (Tokens.reducedMotion) { root.resultPageOffset = 0; return }
    root.resultPageTransitionActive = true
    resultsChromeSlide.stop()
    root.resultPageOffset = 12 * (direction >= 0 ? 1 : -1)
    resultsChromeSlide.restart()
  }

  function openLauncher() {
    root.query = ""
    if (root.viewInput) root.viewInput.text = ""
    root.selectedIndex = 0
    root.promptMode = false
    root.refreshItems()
    root.recompute()
    // Overlay coordinator owns cross-kind closing (shell.qml closeAllExcept):
    // one call replaces the hand-rolled sibling list (which omitted the
    // notification center and the radio dropdowns). activeLauncher bookkeeping
    // stays here; closeAllExcept drives the actual closing.
    if (root.scope && root.scope.closeAllExcept) root.scope.closeAllExcept(root)
    if (root.scope) root.scope.activeLauncher = root
    root.opened = true
  }

  function closeLauncher() {
    if (!root.opened) return
    root.opened = false
    if (root.scope && root.scope.activeLauncher === root) root.scope.activeLauncher = null
  }

  function toggleLauncher() {
    if (root.opened) root.closeLauncher()
    else root.openLauncher()
  }

  function startPrompt(title, error) {
    root.promptTitle = title
    root.promptError = error || ""
    root.query = ""
    if (root.viewInput) root.viewInput.text = ""
    root.promptMode = true
    if (root.viewInput) root.viewInput.forceActiveFocus()
  }

  function exitPrompt() {
    root.promptMode = false
    root.query = ""
    if (root.viewInput) root.viewInput.text = ""
    root.recompute()
  }

  function step(delta) {
    if (root.results.length === 0) return
    root.selectedIndex = (root.selectedIndex + delta + root.results.length) % root.results.length
    if (root.viewList) root.viewList.positionViewAtIndex(root.selectedIndex, ListView.Contain)
  }

  // Clear the query both logically and visually (subclasses can't reach the
  // private search input).
  function resetQuery() {
    root.query = ""
    if (root.viewInput) root.viewInput.text = ""
  }

  function activate() {
    if (!root.deactivatable) return
    if (root.selectedIndex < 0 || root.selectedIndex >= root.results.length) return
    const item = root.results[root.selectedIndex].item
    if (root.closeOnActivate) root.closeLauncher()
    root.activated(item)
  }

  function activateAt(i) {
    root.selectedIndex = i
    root.activate()
  }

  function runCommand(cmd) {
    cmdProc.exec(["sh", "-c", cmd])
  }

  Process {
    id: cmdProc
  }

  Timer {
    id: focusTimer
    interval: 60
    repeat: true
    onTriggered: {
      if (!root.opened) {
        focusTimer.stop()
        return
      }
      const target = root.searchEnabled ? root.viewInput : root.viewNav
      if (!target) return
      target.forceActiveFocus()
      if (target.activeFocus) focusTimer.stop()
    }
  }

  SocketServer {
    active: true
    path: root.sockPath
    handler: Socket {
      onConnectedChanged: {
        if (connected) root.toggleLauncher()
      }
    }
  }

  CastLauncherView {
    id: castView
    controller: root
    Component.onCompleted: root.recompute()
  }
}
