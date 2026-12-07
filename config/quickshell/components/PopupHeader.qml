import QtQuick
import qs

// Icon + title row at the top of a popup card.
Row {
  id: root
  property string title: ""
  property string role: "title"
  property alias icon: iconSlot.data
  width: parent ? parent.width : 0
  spacing: 10
  Item { id: iconSlot; width: childrenRect.width; height: titleLabel.implicitHeight }
  Label { id: titleLabel; text: root.title; role: root.role; anchors.verticalCenter: parent.verticalCenter }
}
