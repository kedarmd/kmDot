import QtQuick
import qs

// One selectable row: leading icon, title + subtitle, optional busy spinner
// and trailing check. Highlighted rows use the primary container pair.
Rectangle {
  id: root
  property string title: ""
  property string subtitle: ""
  property string glyph: ""
  property alias leading: leadingSlot.data
  property alias trailing: trailingSlot.data
  property bool highlighted: false
  property bool busy: false
  property bool checked: false
  property bool enabled: true
  property color subtitleColor: Tokens.on_surface_variant
  signal clicked()

  readonly property color fg: root.highlighted || root.busy ? Tokens.on_primary_container : Tokens.on_surface

  width: parent ? parent.width : 0
  height: root.subtitle !== "" ? 64 : 52
  radius: 12
  opacity: root.enabled ? 1 : 0.55
  color: root.highlighted || root.busy ? Tokens.primaryContainer : Colors.device_inactive
  border.width: root.highlighted || root.busy ? 0 : 1
  border.color: Colors.device_inactive_outline

  Row {
    anchors.fill: parent
    anchors.margins: 14
    spacing: 14
    Item {
      id: leadingSlot
      width: 24; height: parent.height
      R1Icon {
        visible: root.glyph !== ""
        glyph: root.glyph
        color: root.highlighted || root.busy ? Tokens.on_primary_container : Tokens.on_surface_variant
        anchors.verticalCenter: parent.verticalCenter
      }
    }
    Column {
      width: parent.width - leadingSlot.width - spinner.width - 2 * parent.spacing - (root.checked ? 24 : 0) - (trailingSlot.width > 0 ? trailingSlot.width + parent.spacing : 0)
      anchors.verticalCenter: parent.verticalCenter
      Label { width: parent.width; text: root.title; color: root.fg; elide: Text.ElideRight; font.weight: Font.DemiBold }
      Label {
        visible: root.subtitle !== ""
        width: parent.width; text: root.subtitle; role: "caption"
        color: root.highlighted || root.busy ? Tokens.on_primary_container : root.subtitleColor
        elide: Text.ElideRight
      }
    }
    LoadingSpinner {
      id: spinner
      visible: root.busy
      width: visible ? 16 : 0
      color: Tokens.on_primary_container; size: 16
      anchors.verticalCenter: parent.verticalCenter
    }
  }
  Item {
    id: trailingSlot
    z: 1 // above the row MouseArea so trailing controls receive their own clicks
    width: childrenRect.width; height: parent.height
    anchors { right: parent.right; rightMargin: 16 }
  }
  R1Icon {
    visible: root.checked && !root.busy
    anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
    glyph: "\uf00c"
    color: root.fg
  }
  MouseArea {
    anchors.fill: parent
    enabled: root.enabled
    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: root.clicked()
  }
}
