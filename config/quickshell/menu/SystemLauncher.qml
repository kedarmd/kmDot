import QtQuick
import Quickshell
import qs
import "../components"

// Centered PopupBase card with a bento layout for the 5 system power actions:
// 2x2 grid (Lock, Suspend, Log out, Restart) + full-height Shut down tile on the right.
PopupBase {
  id: root

  sockName: "kmdot-system"
  title: "System"
  centerCard: true
  dimBackground: true
  closeButtonVisible: false
  cardWidth: 484
  focusItem: bento

  readonly property var items: [
    { label: "Lock", iconName: "lock", destructive: false, shortcutTarget: "exec:~/.config/kmdot/quickshell/scripts/lock-screen.sh", command: "~/.config/kmdot/quickshell/scripts/lock-screen.sh" },
    { label: "Suspend", iconName: "moon", destructive: false, shortcutTarget: "exec:systemctl suspend", command: "systemctl suspend" },
    { label: "Log out", iconName: "logout", destructive: false, shortcutTarget: "dsp:exit", command: "hyprctl dispatch 'hl.dsp.exit()'" },
    { label: "Restart", iconName: "refresh", destructive: false, shortcutTarget: "exec:systemctl reboot", command: "systemctl reboot" },
    { label: "Shut down", iconName: "power", destructive: true, shortcutTarget: "exec:systemctl poweroff", command: "systemctl poweroff" }
  ]
  property int currentIndex: 0

  readonly property int gridSize: 152
  readonly property int gap: 10
  readonly property int bentoHeight: gridSize * 2 + gap
  readonly property int sideWidth: 112

  function refreshItems() { root.currentIndex = 0 }

  function activate(item) {
    if (!item || !item.command) return
    root.close()
    Quickshell.execDetached(["sh", "-c", item.command])
  }

  function moveHorizontal(dir) {
    const i = root.currentIndex
    if (dir > 0) {
      if (i === 0) root.currentIndex = 1
      else if (i === 1) root.currentIndex = 4
      else if (i === 2) root.currentIndex = 3
      else if (i === 3) root.currentIndex = 4
      else root.currentIndex = 0
    } else {
      if (i === 0) root.currentIndex = 4
      else if (i === 1) root.currentIndex = 0
      else if (i === 2) root.currentIndex = 4
      else if (i === 3) root.currentIndex = 2
      else root.currentIndex = 1
    }
  }

  function moveVertical(dir) {
    const i = root.currentIndex
    if (i < 4) root.currentIndex = (i + 2) % 4
  }

  FocusScope {
    id: bento
    width: parent.width
    height: root.bentoHeight
    focus: true

    Keys.onLeftPressed: root.moveHorizontal(-1)
    Keys.onRightPressed: root.moveHorizontal(1)
    Keys.onUpPressed: root.moveVertical(-1)
    Keys.onDownPressed: root.moveVertical(1)
    Keys.onTabPressed: root.currentIndex = (root.currentIndex + 1) % root.items.length
    Keys.onBacktabPressed: root.currentIndex = (root.currentIndex - 1 + root.items.length) % root.items.length
    Keys.onReturnPressed: root.activate(root.items[root.currentIndex])
    Keys.onEnterPressed: root.activate(root.items[root.currentIndex])
    Keys.onEscapePressed: root.close()

    Row {
      anchors.fill: parent
      spacing: root.gap

      // Left 2x2 grid: Lock, Suspend, Log out, Restart.
      Grid {
        columns: 2
        spacing: root.gap
        width: root.gridSize * 2 + root.gap
        height: root.bentoHeight

        Repeater {
          model: root.items.slice(0, 4)
          delegate: Rectangle {
            id: tile
            required property var modelData
            required property int index
            readonly property bool selected: bento.activeFocus && root.currentIndex === index
            readonly property bool hovered: tileMouse.containsMouse

            width: root.gridSize
            height: root.gridSize
            radius: 12
            color: tile.selected || tile.hovered ? Colors.surface_high : Colors.surface_alt
            border.width: tile.selected ? 1 : 0
            border.color: Colors.outline_variant

            Behavior on color {
              ColorAnimation { duration: Tokens.motionFast; easing.type: Tokens.motionEasing }
            }

            R1Icon {
              anchors { top: parent.top; left: parent.left; topMargin: 18; leftMargin: 18 }
              iconName: tile.modelData.iconName
              font.family: Tokens.fontGlyph
              font.pixelSize: 26
              color: tile.selected || tile.hovered ? Colors.primary : Colors.text
            }

            Label {
              anchors { bottom: parent.bottom; left: parent.left; right: parent.right; bottomMargin: 16; leftMargin: 18; rightMargin: 18 }
              text: tile.modelData.label
              font.pixelSize: Tokens.textSubtitle
              font.weight: tile.selected ? Font.DemiBold : Font.Medium
              color: tile.selected || tile.hovered ? Colors.text : Tokens.on_surface_variant
              elide: Text.ElideRight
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

      // Right full-height destructive tile: Shut down.
      Rectangle {
        id: shutdownTile
        readonly property var modelData: root.items[4]
        readonly property bool selected: bento.activeFocus && root.currentIndex === 4
        readonly property bool hovered: shutdownMouse.containsMouse

        width: root.sideWidth
        height: root.bentoHeight
        radius: 12
        color: shutdownTile.selected || shutdownTile.hovered ? Colors.surface_high : Colors.surface_alt
        border.width: shutdownTile.selected ? 1 : 0
        border.color: Colors.error

        Behavior on color {
          ColorAnimation { duration: Tokens.motionFast; easing.type: Tokens.motionEasing }
        }

        Rectangle {
          width: 6
          height: 6
          radius: 3
          color: Colors.error
          anchors { top: parent.top; right: parent.right; topMargin: 14; rightMargin: 14 }
        }

        Rectangle {
          anchors.centerIn: parent
          anchors.verticalCenterOffset: -14
          width: 52
          height: 52
          radius: 26
          color: shutdownTile.selected || shutdownTile.hovered ? Colors.surface_highest : Colors.surface

          R1Icon {
            anchors.centerIn: parent
            iconName: shutdownTile.modelData.iconName
            font.family: Tokens.fontGlyph
            font.pixelSize: 22
            color: shutdownTile.selected || shutdownTile.hovered ? Colors.error : Colors.text
          }
        }

        Label {
          anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: 16 }
          text: shutdownTile.modelData.label
          font.pixelSize: Tokens.textBody
          font.weight: shutdownTile.selected ? Font.DemiBold : Font.Medium
          color: shutdownTile.selected || shutdownTile.hovered ? Colors.error : Tokens.on_surface_variant
        }

        MouseArea {
          id: shutdownMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            root.currentIndex = 4
            root.activate(shutdownTile.modelData)
          }
        }
      }
    }
  }
}
