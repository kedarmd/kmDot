import QtQuick
import qs
import "../components"

BarModule {
  id: root
  sock: "kmdot-server"

  readonly property bool on: ServerModeState.on

  busy: ServerModeState.busy

  glyph: ""
  active: root.on
  fill: Tokens.primaryContainer
  on_color: Colors.success
  iconForeground: root.on ? Colors.success : Colors.text_alt
  dimmed: !root.busy && !root.on
  tooltipText: "Server mode: " + (root.on ? "On" : "Off")
}
