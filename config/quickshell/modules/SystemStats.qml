import QtQuick
import qs
import "../components"

// Compact vitals beside the everyday controls: CPU busy share and memory
// used share. Pure view over SystemStatsState, which owns the poll, the
// persistence, and the "hidden means nothing runs" rule.
Item {
  id: root
  implicitHeight: 32
  visible: SystemStatsState.anyEnabled
  width: root.visible ? labelRow.implicitWidth + 20 : 0

  property var launcherRef: null

  Behavior on width {
    NumberAnimation { duration: Tokens.motionStandard; easing.type: Tokens.motionEasing }
  }

  function toggleLauncher() {
    if (root.launcherRef) root.launcherRef.toggleLauncher()
  }

  ModulePill {
    id: pill
    anchors.centerIn: parent
    width: root.width
    height: 32
    hovered: mouse.containsMouse
    pressed: mouse.pressed
  }

  Row {
    id: labelRow
    anchors.centerIn: parent
    spacing: 10

    Row {
      visible: SystemStatsState.cpuEnabled
      anchors.verticalCenter: parent.verticalCenter
      spacing: 4

      R1Icon {
        anchors.verticalCenter: parent.verticalCenter
        iconName: "cpu"
        font.family: Tokens.fontGlyph
        font.pixelSize: Tokens.textSubtitle
        color: SystemStatsState.cpuHot ? Colors.warning : Colors.text_alt
      }

      Label {
        anchors.verticalCenter: parent.verticalCenter
        width: 30
        horizontalAlignment: Text.AlignRight
        text: SystemStatsState.cpuText
        font.pixelSize: Tokens.textCaption
        font.weight: Font.Medium
        color: SystemStatsState.cpuHot ? Colors.warning : Colors.text_alt
      }
    }

    Row {
      visible: SystemStatsState.memEnabled
      anchors.verticalCenter: parent.verticalCenter
      spacing: 4

      R1Icon {
        anchors.verticalCenter: parent.verticalCenter
        iconName: "memory"
        font.family: Tokens.fontGlyph
        font.pixelSize: Tokens.textSubtitle
        color: SystemStatsState.memHot ? Colors.warning : Colors.text_alt
      }

      Label {
        anchors.verticalCenter: parent.verticalCenter
        width: 30
        horizontalAlignment: Text.AlignRight
        text: SystemStatsState.memText
        font.pixelSize: Tokens.textCaption
        font.weight: Font.Medium
        color: SystemStatsState.memHot ? Colors.warning : Colors.text_alt
      }
    }
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton
    cursorShape: Qt.PointingHandCursor
    onClicked: root.toggleLauncher()
  }
}
