import QtQuick
import Quickshell
import Quickshell.Io
import qs
import "../components"

PopupBase {
  id: root
  sockName: "kmdot-subscription-quotas"
  cardWidth: 424
  cardMinHeight: 360

  property var providers: []
  property string errorText: ""
  property bool loading: false

  function refreshItems() {
    if (quotaProc.running) return
    loading = true
    errorText = ""
    quotaProc.exec(["node", Quickshell.env("HOME") + "/.config/kmdot/quickshell/scripts/subscription-quotas.mjs"])
  }

  function applyResult(text) {
    loading = false
    try {
      const result = JSON.parse(text)
      providers = result.providers || []
    } catch (error) {
      providers = []
      errorText = "Could not parse subscription quota data"
    }
  }

  Process {
    id: quotaProc
    stdout: StdioCollector { onStreamFinished: root.applyResult(String(this.text)) }
    onExited: if (exitCode !== 0 && root.loading) { root.loading = false; root.errorText = "Could not run quota checks" }
  }

  PopupHeader {
    title: "Plan usage"
    role: "heading"
    icon: R1Icon { glyph: "\uf121"; font.pixelSize: Tokens.textHeading; color: Tokens.primary }
  }

  Label { role: "error"; visible: root.errorText !== ""; width: parent.width; text: root.errorText; wrapMode: Text.WordWrap }
  Row {
    visible: root.loading
    width: parent.width
    height: 42
    spacing: 10
    LoadingSpinner { color: Tokens.primary; anchors.verticalCenter: parent.verticalCenter; size: 20; running: root.opened && root.loading }
    Label { role: "hint"; text: "Checking subscriptions…"; anchors.verticalCenter: parent.verticalCenter }
  }

  Column {
    width: parent.width
    spacing: 10
    Repeater {
      model: root.providers
      delegate: Rectangle {
        required property var modelData
        width: parent.width
        height: cardColumn.implicitHeight + 24
        radius: 12
        color: Tokens.surfaceContainer
        Column {
          id: cardColumn
          anchors.fill: parent
          anchors.margins: 12
          spacing: 8
          Label { role: "section"; text: modelData.name }
          Label { role: "hint"; visible: !!modelData.error; width: parent.width; text: modelData.error || ""; wrapMode: Text.WordWrap }
          Repeater {
            model: modelData.rows || []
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
                text: modelData.resetsAt > 0 ? "Resets " + Qt.formatDateTime(new Date(modelData.resetsAt), "ddd, HH:mm") : "Reset time unavailable"
              }
            }
          }
        }
      }
    }
  }

  bottomContent: Item {
    width: parent.width
    height: 34
    Label { role: "hint"; anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; text: root.providers.length ? "Updated " + Qt.formatDateTime(new Date(), "HH:mm") : "Quota data is read locally" }
    PillButton {
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      width: 120
      text: "Refresh"
      filled: true
      enabled: !quotaProc.running
      onClicked: root.refreshItems()
    }
  }
}
