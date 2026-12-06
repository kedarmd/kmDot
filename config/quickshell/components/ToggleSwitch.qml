import QtQuick
import qs

// Single on/off switch used by every settings row.
Rectangle {
  id: root
  property bool checked: false
  property bool enabled: true
  signal toggled()

  implicitWidth: 52
  implicitHeight: 32
  radius: height / 2
  color: root.checked ? Colors.control : Colors.control_off
  border.width: root.checked ? 0 : 1
  border.color: Colors.control_off_outline
  opacity: root.enabled ? 1 : 0.5

  Rectangle {
    width: 24; height: 24; radius: 12
    anchors.verticalCenter: parent.verticalCenter
    x: root.checked ? parent.width - width - 4 : 4
    color: root.checked ? Colors.on_control : Colors.on_control_off
    Behavior on x { NumberAnimation { duration: Tokens.motionFast; easing.type: Tokens.motionEasing } }
  }
  MouseArea {
    anchors.fill: parent
    enabled: root.enabled
    cursorShape: Qt.PointingHandCursor
    onClicked: root.toggled()
  }
}
