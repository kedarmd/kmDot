import QtQuick
import qs
import "../components"

Column {
  id: root
  spacing: 16
  required property var providers

  function quotaTime(timestamp) { return Qt.formatDateTime(new Date(timestamp), "ddd, h:mm AP") }

  Repeater {
    model: root.providers
    delegate: Rectangle {
      id: providerCard
      required property var modelData
      readonly property var snapshot: modelData.snapshot
      width: parent.width
      height: cardColumn.implicitHeight + 30
      radius: 12
      color: Tokens.surfaceContainer
      Column {
        id: cardColumn
        anchors.fill: parent
        anchors.margins: 14
        anchors.topMargin: 15
        anchors.bottomMargin: 15
        spacing: 8
        Row {
          width: parent.width
          spacing: 8
          Label { role: "section"; text: providerCard.modelData.installed?.name || "" }
          Label {
            role: "caption"
            visible: !!providerCard.snapshot.updatedAt
            text: visible ? "As of " + root.quotaTime(providerCard.snapshot.updatedAt) : ""
            anchors.verticalCenter: parent.verticalCenter
          }
        }
        Label {
          role: "hint"
          visible: text !== ""
          width: parent.width
          text: providerCard.modelData.running && !providerCard.snapshot.updatedAt ? "Checking quota…" : providerCard.modelData.error
          wrapMode: Text.WordWrap
        }
        Repeater {
          model: providerCard.snapshot.rows || []
          delegate: Column {
            required property var modelData
            width: cardColumn.width
            spacing: 5
            Row {
              width: parent.width
              Label { text: modelData.label + (modelData.group ? " · " + modelData.group : ""); width: parent.width - percentLabel.implicitWidth - 8; elide: Text.ElideRight; color: Tokens.on_surface_variant }
              Label { id: percentLabel; text: modelData.usedPercent + "% used"; font.weight: Font.DemiBold }
            }
            Rectangle {
              width: parent.width
              height: 6
              radius: 3
              color: Tokens.surfaceContainerHigh
              Rectangle { width: parent.width * Math.max(0, Math.min(100, modelData.usedPercent)) / 100; height: parent.height; radius: parent.radius; color: modelData.usedPercent >= 90 ? Tokens.error : Tokens.primary }
            }
            Label {
              role: "caption"
              visible: modelData.resetsAt > 0
              text: modelData.resetsAt > 0 ? "Resets " + root.quotaTime(modelData.resetsAt) : "Reset time unavailable"
            }
          }
        }
      }
    }
  }
}
