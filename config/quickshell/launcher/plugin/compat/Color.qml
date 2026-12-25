pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../core/Theme.js" as Theme

Singleton {
  id: colors
  // A complete Tokyo Night fallback allows first launch before kmDot is synced.
  property bool loaded: false
  property string lastError: ""
  property bool unavailable: false
  property var palette: ({ surface: "#1a1b26", surface_high: "#343a55", text: "#c0caf5", primary: "#7aa2f7", primary_container: "#343a55", on_primary_container: "#c0caf5", outline_variant: "#3b4261" })
  readonly property string themePath: Quickshell.env("KMDOT_LAUNCHER_THEME_FILE") || (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/kmdot/quickshell/Colors.qml"
  readonly property var menu: ({ background: palette.surface || palette.surface_high, text: palette.text, selectedText: palette.text, selectedBackground: palette.surface_high, border: palette.outline_variant })
  function refresh() { paletteFile.reload() }
  // kmDot sync can remove this directory and recreate it later. A watcher on
  // the old directory cannot see its replacement; retry only while unavailable.
  Timer {
    interval: 500
    repeat: true
    running: colors.unavailable
    onTriggered: colors.refresh()
  }
  FileView {
    id: paletteFile
    path: colors.themePath
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoadFailed: {
      colors.unavailable = true
      colors.lastError = "kmDot palette unavailable; retrying with previous colors"
    }
    onLoaded: {
      colors.unavailable = false
      try { colors.palette = Theme.parse(text()); colors.loaded = true; colors.lastError = "" }
      catch (e) { colors.lastError = String(e); console.warn("[kmdot-launcher] keeping previous theme: " + e) }
    }
  }
}
