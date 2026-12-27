pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "components"
import qs

// Tint only the material, never its text, icons or selection indicators.
Singleton {
  property alias enabled: settings.transparency

  JsonState {
    path: Quickshell.statePath("appearance.json")
    adapter: JsonAdapter {
      id: settings
      property bool transparency: true
    }
  }

  function tint(source: color, alpha: real): color {
    return enabled ? Qt.rgba(source.r, source.g, source.b, alpha) : source
  }

  readonly property color bar: tint(Colors.surface, 0.75)
  readonly property color panel: tint(Colors.surface, 0.82)
  readonly property color launcher: tint(Colors.surface, 0.85)
  readonly property color well: tint(Colors.surface_alt, 0.72)
  readonly property color edge: enabled ? tint(Colors.text, 0.24) : Colors.outline_variant
  readonly property color shadow: enabled ? tint(Colors.scrim, 0.22) : Colors.scrim
}
