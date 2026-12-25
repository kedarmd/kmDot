import QtQuick
import "../compat"
import "../compat" as Compat

Row {
  id: hint

  property string keys: ""
  property color color: "white"
  property string fontFamily: Style.iconFamily
  property int pixelSize: Style.font.caption
  property real zoom: 1

  spacing: Math.max(2, Math.round(Style.space(3) * hint.zoom))

  Repeater {
    model: hint.keys ? hint.keys.split(" ") : []

    Rectangle {
      required property string modelData
      height: label.implicitHeight + Math.round(Style.space(4) * hint.zoom)
      width: Math.max(height, label.implicitWidth + Math.round(Style.space(10) * hint.zoom))
      radius: Math.round(Style.space(5) * hint.zoom)
      color: Compat.Color.palette.surface_alt || Util.alpha(hint.color, 0.08)
      border.width: 1
      border.color: Compat.Color.palette.outline_variant || Util.alpha(hint.color, 0.15)

      Text {
        id: label
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: parent.modelData
        color: hint.color
        opacity: 0.85
        font.family: hint.fontFamily
        font.pixelSize: Math.round(hint.pixelSize * hint.zoom)
      }
    }
  }
}
