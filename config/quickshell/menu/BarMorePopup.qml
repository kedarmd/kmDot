import QtQuick
import qs
import "../components"
import "../modules"

PopupBase {
  id: root
  sockName: "kmdot-bar-more"
  title: "Extras"
  cardWidth: 360
  focusItem: displayAction

  function showPanel(panel) {
    root.inheritAnchor(panel)
    panel.open()
  }

  // Reuse the existing status owners and actions, including mode polling.
  Item {
    visible: false
    AttentionMode { id: attention }
    ServerMode { id: server; popupRef: root.scope.serverModeDropdown }
    Bluetooth { id: bluetooth; popupRef: root.scope.bluetoothDropdown }
  }

  Column {
    width: parent.width
    spacing: 16

    PopupHeader {
      title: "Extras"
      icon: R1Icon { glyph: "\uf141"; font.pixelSize: Tokens.textTitle; color: Colors.primary }
    }

    Column {
      width: parent.width
      spacing: 8

      Grid {
        width: parent.width
        columns: 2
        spacing: 8
        readonly property real tileWidth: (width - spacing) / 2

        PillButton {
          id: displayAction
          width: parent.tileWidth
          implicitHeight: 48
          filled: true
          iconName: "display"
          text: "Display"
          onClicked: root.showPanel(root.scope.displayPopup)
        }
        PillButton {
          width: parent.tileWidth
          implicitHeight: 48
          filled: true
          iconName: bluetooth.iconName
          text: "Bluetooth"
          active: bluetooth.btEnabled
          onClicked: root.showPanel(root.scope.bluetoothDropdown)
        }
        PillButton {
          width: parent.tileWidth
          implicitHeight: 48
          filled: true
          iconName: attention.attentionOn ? "eye" : "eye-off"
          text: "Attention"
          active: attention.attentionOn
          onClicked: attention.toggleMode()
        }
        PillButton {
          width: parent.tileWidth
          implicitHeight: 48
          filled: true
          glyph: "\uf233"
          text: "Server"
          active: server.on
          onClicked: root.showPanel(root.scope.serverModeDropdown)
        }
      }

      PillButton {
        width: parent.width
        implicitHeight: 48
        filled: true
        glyph: "\uf121"
        text: "AI usage"
        onClicked: root.showPanel(root.scope.openCodeUsagePopup)
      }
    }
  }
}
