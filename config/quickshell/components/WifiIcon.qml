import QtQuick
import qs

// Shared Wi-Fi state marker. Shows signal strength when `signal` is in 0..100,
// falling back to a plain on/off glyph when strength is unavailable.
R1Icon {
  id: root
  property bool connected: false
  property bool radioEnabled: true
  property int signal: -1

  font.pixelSize: Tokens.textHeading
  iconName: !root.radioEnabled ? "wifi-off"
    : root.signal >= 70 ? "wifi-connected-high"
    : root.signal >= 40 ? "wifi-connected-medium"
    : root.signal >= 0 ? "wifi-connected-low"
    : "wifi"
}
