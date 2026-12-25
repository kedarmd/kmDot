import QtQuick
import Quickshell
import qs
import "../components"

// Compact power overlay: five spatial tiles, arrows/Tab/Enter/Escape or pointer.
PopupBase {
  id: root

  sockName: "kmdot-system"
  title: "System"
  centerCard: true
  dimBackground: true
  closeButtonVisible: false
  cardWidth: 440
  focusItem: tiles

  readonly property var items: [
    { label: "Lock", glyph: "\uf023", shortcutTarget: "exec:~/.config/kmdot/quickshell/scripts/lock-screen.sh", command: "~/.config/kmdot/quickshell/scripts/lock-screen.sh" },
    { label: "Suspend", glyph: "\uf186", shortcutTarget: "exec:systemctl suspend", command: "systemctl suspend" },
    { label: "Log out", glyph: "\uf08b", shortcutTarget: "dsp:exit", command: "hyprctl dispatch 'hl.dsp.exit()'" },
    { label: "Restart", glyph: "\uf021", shortcutTarget: "exec:systemctl reboot", command: "systemctl reboot" },
    { label: "Shut down", glyph: "\uf011", shortcutTarget: "exec:systemctl poweroff", command: "systemctl poweroff" }
  ]
  property int currentIndex: 0

  function activate(item) {
    if (!item || !item.command) return
    root.close()
    Quickshell.execDetached(["sh", "-c", item.command])
  }

  function refreshItems() { root.currentIndex = 0 }

  FocusScope {
    id: tiles
    width: parent.width
    height: 72
    focus: true

    function move(step) {
      root.currentIndex = (root.currentIndex + step + root.items.length) % root.items.length
    }
    Keys.onLeftPressed: move(-1)
    Keys.onRightPressed: move(1)
    Keys.onUpPressed: move(-1)
    Keys.onDownPressed: move(1)
    Keys.onTabPressed: move(1)
    Keys.onBacktabPressed: move(-1)
    Keys.onReturnPressed: root.activate(root.items[root.currentIndex])
    Keys.onEnterPressed: root.activate(root.items[root.currentIndex])
    Keys.onEscapePressed: root.close()

    Row {
      spacing: 8
      Repeater {
        model: root.items
        delegate: Rectangle {
          id: tile
          required property var modelData
          required property int index
          readonly property bool selected: tiles.activeFocus && root.currentIndex === index
          width: 72
          height: 72
          radius: 12
          color: tileMouse.containsMouse ? Colors.surface_high : Colors.surface_alt
          border.width: tile.selected ? 2 : 0
          border.color: Colors.focus
          Behavior on color {
            ColorAnimation { duration: Tokens.motionFast; easing.type: Tokens.motionEasing }
          }

          Column {
            anchors.centerIn: parent
            spacing: 8
            R1Icon {
              anchors.horizontalCenter: parent.horizontalCenter
              glyph: tile.modelData.glyph
              font.family: Tokens.fontGlyph
              font.pixelSize: 20
              color: tile.selected || tileMouse.containsMouse ? Colors.text : Tokens.on_surface_variant
            }
            Label {
              anchors.horizontalCenter: parent.horizontalCenter
              role: "caption"
              text: tile.modelData.label
              color: tile.selected || tileMouse.containsMouse ? Colors.text : Tokens.on_surface_variant
            }
          }
          MouseArea {
            id: tileMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              root.currentIndex = tile.index
              root.activate(tile.modelData)
            }
          }
        }
      }
    }
  }
}
