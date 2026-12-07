import QtQuick
import qs
import "../components"

Column {
  id: root
  spacing: 16
  signal back()
  readonly property var adjustment: DisplayColorState.adjustment(DisplayState.selectedName)
  readonly property bool changed: adjustment.contrast !== 1 || adjustment.saturation !== 1 || adjustment.gamma !== 1

  PillButton {
    text: "Display"; glyph: "\uf060"; outlined: true
    onClicked: root.back()
  }
  Column {
    width: parent.width; spacing: 6
    Label { role: "heading"; text: "Color adjustment" }
    Label {
      role: "caption"; width: parent.width
      text: DisplayState.selectedName + " · " + (root.changed ? "Custom" : "Default")
    }
  }
  Label {
    role: "caption"; width: parent.width; wrapMode: Text.WordWrap
    text: DisplayColorState.supported ? "Fine-tune how this screen looks. Changes apply as you adjust." : DisplayColorState.unavailableReason
  }
  Repeater {
    model: DisplayColorState.supported ? [
      { key: "contrast", label: "Contrast", min: 0.5, max: 1.5, hint: "Softer blacks and whites ↔ stronger contrast" },
      { key: "saturation", label: "Saturation", min: 0, max: 2, hint: "Grayscale ↔ richer colors" },
      { key: "gamma", label: "Midtones", min: 0.7, max: 1.3, hint: "Darker ↔ lighter middle tones" }
    ] : []
    delegate: Column {
      required property var modelData
      width: root.width; spacing: 6
      Item {
        width: parent.width; height: colorLabel.implicitHeight
        Label { id: colorLabel; role: "section"; text: modelData.label.toUpperCase() }
        Label {
          anchors.right: parent.right
          role: "caption"
          text: Math.round(root.adjustment[modelData.key] * 100) + "%"
          color: Colors.primary
        }
      }
      ThumbSlider {
        value: (root.adjustment[modelData.key] - modelData.min) / (modelData.max - modelData.min)
        wheelStep: 0.01 / (modelData.max - modelData.min)
        activeFocusOnTab: true
        Keys.onLeftPressed: changed(Math.max(0, value - wheelStep))
        Keys.onRightPressed: changed(Math.min(1, value + wheelStep))
        Rectangle {
          anchors { fill: parent; margins: -3 }
          radius: 13; color: "transparent"
          border.width: parent.activeFocus ? 2 : 0; border.color: Colors.focus
        }
        onChanged: v => DisplayColorState.setValue(modelData.key, modelData.min + v * (modelData.max - modelData.min))
      }
      Label { role: "hint"; width: parent.width; wrapMode: Text.WordWrap; text: modelData.hint }
    }
  }
  PillButton {
    visible: DisplayColorState.supported
    text: "Reset to default"; glyph: "\uf0e2"; outlined: true
    enabled: root.changed
    onClicked: DisplayColorState.reset()
  }
  Label {
    role: "error"
    width: parent.width; wrapMode: Text.WordWrap
    visible: DisplayColorState.error !== ""
    text: DisplayColorState.error
  }
}
