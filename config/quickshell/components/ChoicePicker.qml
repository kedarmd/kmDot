import QtQuick
import QtQuick.Controls.Basic as Controls
import qs

// Keep native ComboBox keyboard, pointer, dismissal and accessibility behavior.
Controls.ComboBox {
  id: picker
  implicitHeight: 36
  leftPadding: 12
  rightPadding: 34
  onVisibleChanged: if (!visible) popup.close()

  contentItem: Label {
    text: picker.displayText
    verticalAlignment: Text.AlignVCenter
    font.weight: Font.DemiBold
    elide: Text.ElideRight
  }
  indicator: R1Icon {
    anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
    iconName: "chevron-down"
    rotation: picker.popup.visible ? 180 : 0
    color: Tokens.on_surface_variant
  }
  background: Rectangle {
    radius: 8
    color: picker.hovered || picker.down ? Tokens.surfaceContainerHigh : Tokens.surfaceContainer
    border.width: picker.visualFocus ? 2 : 0
    border.color: Colors.focus
  }
  delegate: Controls.ItemDelegate {
    id: option
    required property int index
    width: picker.popup.availableWidth
    height: picker.height
    highlighted: picker.highlightedIndex === index
    readonly property bool chosen: picker.currentIndex === index
    rightPadding: 32
    contentItem: Label {
      text: picker.textAt(option.index)
      elide: Text.ElideRight
      verticalAlignment: Text.AlignVCenter
      font.weight: option.chosen ? Font.DemiBold : Font.Normal
    }
    R1Icon {
      anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
      visible: option.chosen
      iconName: "check"
      color: Tokens.primary
    }
    background: Rectangle {
      radius: 8
      color: option.highlighted ? Tokens.surfaceContainerHighest : Tokens.surfaceContainerHigh
    }
  }
  popup: Controls.Popup {
    y: picker.height + 6
    width: picker.width
    padding: 6
    implicitHeight: Math.min(picker.count, 8) * picker.height + 2 * padding
    contentItem: ListView {
      clip: true
      model: picker.delegateModel
      currentIndex: picker.highlightedIndex
      boundsBehavior: Flickable.StopAtBounds
    }
    background: Rectangle { radius: 12; color: Tokens.surfaceContainerHigh; border.color: Tokens.outlineVariant }
  }
}
