import QtQuick
import qs

// "Wi-Fi is on / subtitle ........ [switch]" master row.
Item {
  id: root
  property string title: ""
  property string subtitle: ""
  property alias checked: toggle.checked
  property alias toggleEnabled: toggle.enabled
  signal toggled()
  width: parent ? parent.width : 0
  height: root.subtitle !== "" ? 56 : 40
  Column {
    anchors { left: parent.left; right: toggle.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
    spacing: 4
    Label { width: parent.width; text: root.title; role: "subtitle"; elide: Text.ElideRight }
    Label { visible: root.subtitle !== ""; width: parent.width; text: root.subtitle; role: "caption"; elide: Text.ElideRight }
  }
  ToggleSwitch {
    id: toggle
    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
    onToggled: root.toggled()
  }
}
