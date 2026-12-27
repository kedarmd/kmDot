import QtQuick
import QtQuick.Layouts
import qs

Rectangle {
  id: root
  required property var options
  required property int currentValue
  signal activated(int value)

  implicitHeight: 32
  radius: 8
  color: Glass.well

  // Moving focus must not apply a power profile. PillButton handles activation.
  function moveFocus(index, step) {
    for (let i = 1; i < buttons.count; ++i) {
      const next = buttons.itemAt((index + step * i + buttons.count) % buttons.count)
      if (next.enabled) {
        next.forceActiveFocus()
        return
      }
    }
  }

  RowLayout {
    anchors.fill: parent
    anchors.margins: 2
    spacing: 2
    uniformCellSizes: true
    Repeater {
      id: buttons
      model: root.options
      delegate: PillButton {
        required property int index
        required property var modelData
        Layout.fillWidth: true
        Layout.fillHeight: true
        implicitHeight: 28
        radius: 6
        filled: true
        inactiveFillColor: "transparent"
        textSize: Tokens.textCaption
        text: modelData.label
        enabled: modelData.enabled !== false
        active: root.currentValue === modelData.value
        onClicked: root.activated(modelData.value)
        Keys.onLeftPressed: root.moveFocus(index, -1)
        Keys.onRightPressed: root.moveFocus(index, 1)
      }
    }
  }
}
