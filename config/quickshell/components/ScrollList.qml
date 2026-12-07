import QtQuick
import qs

// Height-capped vertical list with the shared slim scrollbar. Children go
// straight into the inner Column.
Item {
  id: root
  default property alias content: column.data
  property real maxHeight: 232
  property real minHeight: 48
  property real spacing: 8

  width: parent ? parent.width : 0
  height: Math.min(Math.max(column.implicitHeight, minHeight), maxHeight)

  Flickable {
    id: flick
    anchors.fill: parent
    clip: true
    contentWidth: width
    contentHeight: column.implicitHeight
    boundsBehavior: Flickable.StopAtBounds
    Column {
      id: column
      width: flick.width - 8
      spacing: root.spacing
    }
  }
  Rectangle {
    visible: flick.contentHeight > flick.height
    width: 4; radius: 2
    color: Tokens.mutedText
    opacity: 0.6
    z: 2
    anchors.right: parent.right
    anchors.rightMargin: 1
    height: Math.max(24, flick.height * flick.height / flick.contentHeight)
    y: flick.contentY * (flick.height - height) / Math.max(1, flick.contentHeight - flick.height)
  }
}
