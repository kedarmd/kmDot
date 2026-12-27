import QtQuick
import Quickshell
import Quickshell.Io
import qs
import "../components"

Column {
  id: root
  spacing: 16
  required property var providers

  readonly property string helper: Quickshell.env("HOME") + "/.config/kmdot/quickshell/scripts/subscription-quotas.mjs"
  readonly property bool refreshing: codexProc.running || antigravityProc.running
  readonly property var codexSnapshot: quotaCache.codex || ({})
  property string codexError: ""
  property string antigravityError: ""
  property double codexAttempt: 0
  property double antigravityAttempt: 0

  function quotaTime(timestamp) { return Qt.formatDateTime(new Date(timestamp), "ddd, h:mm AP") }

  function refreshQuotas(force) {
    const now = Date.now()
    const lastCodex = Math.max(root.codexAttempt, root.codexSnapshot.live ? root.codexSnapshot.updatedAt : 0)
    if (providers.some(agent => agent.id === "codex") && !codexProc.running && (force || now - lastCodex >= 60000)) {
      root.codexAttempt = now
      root.codexError = ""
      codexProc.exec(["node", root.helper, "codex", "--live"])
    }
    const last = Math.max(root.antigravityAttempt, quotaCache.snapshot.updatedAt || 0)
    if (providers.some(agent => agent.id === "antigravity") && !antigravityProc.running && (force || now - last >= 60000)) {
      root.antigravityAttempt = now
      antigravityProc.exec(["node", root.helper, "antigravity"])
    }
  }

  function applyResult(text, isCodex) {
    let result
    try { result = JSON.parse(text) } catch (_) { result = null }
    const ok = Array.isArray(result?.rows) && result.rows.length > 0
    const error = ok ? "" : (result?.error || "Could not read quota data")
    if (isCodex) {
      if (ok && result.updatedAt > (root.codexSnapshot.updatedAt || 0)) quotaCache.codex = result
      if (result?.live || !result) root.codexError = error
    } else {
      if (ok) quotaCache.snapshot = result
      root.antigravityError = error
    }
  }

  JsonState {
    path: Quickshell.statePath("subscription-quotas.json")
    adapter: JsonAdapter {
      id: quotaCache
      property var snapshot: ({})
      property var codex: ({})
    }
  }

  Process {
    id: codexProc
    stdout: SplitParser { onRead: data => { if (data.trim()) root.applyResult(data, true) } }
    onExited: function(exitCode) { if (exitCode !== 0) root.codexError = "Could not refresh Codex quota" }
  }

  Process {
    id: antigravityProc
    stdout: StdioCollector { onStreamFinished: root.applyResult(String(this.text), false) }
  }

  Repeater {
    model: root.providers
    delegate: Rectangle {
      id: providerCard
      required property var modelData
      readonly property bool isCodex: modelData.id === "codex"
      readonly property var snapshot: isCodex ? root.codexSnapshot : quotaCache.snapshot
      readonly property string error: isCodex ? root.codexError : root.antigravityError
      readonly property bool pending: isCodex ? codexProc.running : antigravityProc.running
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
          Label { role: "section"; text: providerCard.modelData.name }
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
          text: providerCard.pending && !providerCard.snapshot.updatedAt ? "Checking quota…" : providerCard.error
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
