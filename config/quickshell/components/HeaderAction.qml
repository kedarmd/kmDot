import QtQuick
import qs

Rectangle {
  id: action
  property string iconName: ""
  property string glyph: ""
  property bool busy: false
  property bool enabled: true
  signal clicked()
  width: 32; height: 32; radius: 8
  opacity: action.enabled ? 1 : 0.38
  color: hit.containsMouse && action.enabled ? Colors.surface_alt : "transparent"
  activeFocusOnTab: action.enabled
  border.width: action.activeFocus ? 2 : 0
  border.color: Colors.focus
  Keys.onReturnPressed: if (action.enabled) action.clicked()
  Keys.onEnterPressed: if (action.enabled) action.clicked()
  Keys.onSpacePressed: if (action.enabled) action.clicked()
  R1Icon {
    visible: !action.busy
    anchors.centerIn: parent
    iconName: action.iconName
    glyph: action.glyph
    color: hit.containsMouse && action.enabled ? Colors.text : Tokens.on_surface_variant
  }
  LoadingSpinner { visible: action.busy; anchors.centerIn: parent; size: 16; color: Tokens.on_surface_variant }
  MouseArea {
    id: hit
    anchors.fill: parent
    hoverEnabled: true
    enabled: action.enabled
    cursorShape: Qt.PointingHandCursor
    onClicked: action.clicked()
  }
}
