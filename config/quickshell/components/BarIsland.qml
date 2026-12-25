import QtQuick
import qs

Rectangle {
  default property alias modules: row.data

  width: row.implicitWidth
  height: Tokens.barIslandHeight
  radius: 8
  color: "transparent"
  border.width: 0

  Row {
    id: row
    anchors.centerIn: parent
  }
}
