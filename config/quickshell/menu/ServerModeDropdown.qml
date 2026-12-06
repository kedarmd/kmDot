import QtQuick
import Quickshell
import Quickshell.Io
import qs
import "../components"
import "../components/serverstatus.js" as ServerStatus

PopupBase {
  id: root
  sockName: "kmdot-server"
  cardWidth: 424
  cardRadius: 20
  cardBorderWidth: 1
  cardBorderColor: Colors.outline_variant
  cardMinHeight: 0

  property string mode: "off"
  property string inhibitor: "inactive"
  property string tailscale: "inactive"
  property string tailscaleIp: ""
  property string jellyfin: "inactive"
  property string busyAction: ""
  property string errorText: ""
  property string failedService: ""
  property string failedServiceAction: ""
  readonly property bool busy: root.busyAction !== ""

  readonly property bool on: root.mode === "on"

  function applyStatus(text) {
    const s = ServerStatus.parseServerStatus(text)
    root.mode = s.mode
    root.inhibitor = s.inhibitor
    root.tailscale = s.tailscale
    root.tailscaleIp = s.tailscaleIp
    root.jellyfin = s.jellyfin
  }

  function refresh() {
    statusProc.exec(["sh", "-c", "$HOME/.config/kmdot/quickshell/scripts/server-mode.sh status"])
  }

  function toggleServerMode(noServices) {
    root.errorText = ""
    root.failedService = ""
    root.busyAction = noServices ? "mode:nosvc" : "mode"
    const flag = noServices ? " --no-services" : ""
    modeProc.exec(["sh", "-c", "$HOME/.config/kmdot/quickshell/scripts/server-mode.sh " + (root.on ? "off" : "on") + flag])
  }

  function serviceAction(name, action) {
    root.errorText = ""
    root.busyAction = "service:" + name
    root.failedService = name
    root.failedServiceAction = action
    serviceProc.exec(["sh", "-c", "$HOME/.config/kmdot/quickshell/scripts/server-mode.sh service " + name + " " + action])
  }

  function refreshItems() {
    root.errorText = ""
    root.refresh()
  }

  Timer {
    interval: 3000
    repeat: true
    running: root.opened
    onTriggered: root.refresh()
  }

  Process {
    id: statusProc
    stdout: StdioCollector {
      onStreamFinished: root.applyStatus(String(this.text))
    }
  }

  Process {
    id: modeProc
    stderr: StdioCollector {}
    onExited: function(exitCode) {
      root.busyAction = ""
      if (exitCode !== 0)
        root.errorText = String(modeProc.stderr.text).trim() || "Could not change server mode"
      root.refresh()
    }
  }

  Process {
    id: serviceProc
    stderr: StdioCollector {}
    onExited: function(exitCode) {
      root.busyAction = ""
      if (exitCode !== 0)
        root.errorText = String(serviceProc.stderr.text).trim() || "Could not change service state"
      root.refresh()
    }
  }

  readonly property bool serviceFailed: !!root.errorText && !!root.failedService
  readonly property var services: [
    { name: "Tailscale", service: "tailscale", state: root.tailscale, detail: root.tailscaleIp || "Private network", icon: "globe" },
    { name: "Jellyfin", service: "jellyfin", state: root.jellyfin, detail: "Media server", icon: "play-circle-outline" }
  ]

  Column {
    width: parent.width
    spacing: 12

    PopupHeader { title: "Server mode"; icon: R1Icon { glyph: "\uf233"; font.pixelSize: Tokens.textTitle } }

    // ---- normal view ----
    SettingToggleRow {
      visible: !root.serviceFailed
      title: "Keep the laptop available"
      subtitle: "Sleep " + (root.inhibitor === "active" ? "blocked" : "allowed") + " · Screen follows idle"
      checked: root.on
      toggleEnabled: !root.busy
      onToggled: root.toggleServerMode(true)
    }
    Row {
      visible: !root.serviceFailed
      width: parent.width
      spacing: 8
      PillButton {
        width: 224; filled: true; active: true; enabled: !root.busy
        text: root.busyAction === "mode" ? "Working…" : root.on ? "Turn off + services" : "Turn on + services"
        onClicked: root.toggleServerMode(false)
      }
      PillButton {
        width: parent.width - 232; filled: true; enabled: !root.busy
        text: root.busyAction === "mode:nosvc" ? "Working…" : "Mode only"
        onClicked: root.toggleServerMode(true)
      }
    }
    Label { visible: !root.serviceFailed; text: "SERVICES"; role: "section" }
    Repeater {
      model: root.serviceFailed ? [] : root.services
      delegate: ListCard {
        required property var modelData
        title: modelData.name
        subtitle: (modelData.state === "active" ? "Running" : "Stopped") + " · " + modelData.detail
        highlighted: modelData.state === "active"
        leading: R1Icon { iconName: modelData.icon; font.pixelSize: Tokens.textHeading; anchors.centerIn: parent }
        trailing: PillButton {
          anchors.verticalCenter: parent.verticalCenter
          width: 72; filled: true; inactiveFillColor: Colors.surface; enabled: !root.busy
          text: root.busyAction === "service:" + modelData.service ? "…" : modelData.state === "active" ? "Stop" : "Start"
          onClicked: root.serviceAction(modelData.service, modelData.state === "active" ? "stop" : "start")
        }
      }
    }
    ListCard {
      visible: !root.serviceFailed
      title: "Sleep is " + (root.inhibitor === "active" ? "blocked" : "allowed")
      subtitle: "Battery safeguards stay active"
      leading: R1Icon { glyph: root.inhibitor === "active" ? "\uf023" : "\uf09c"; font.pixelSize: Tokens.textHeading; anchors.centerIn: parent }
    }
    Label { visible: !root.serviceFailed && !!root.errorText; width: parent.width; text: root.errorText; role: "error" }

    // ---- service failure view ----
    Label {
      visible: root.serviceFailed
      width: parent.width
      text: "Couldn't " + root.failedServiceAction + " " + (root.failedService === "jellyfin" ? "Jellyfin" : "Tailscale")
      role: "heading"; color: Tokens.errorText; wrapMode: Text.WordWrap
    }
    Label {
      visible: root.serviceFailed
      width: parent.width
      text: "Server mode is still " + (root.on ? "on" : "off") + ". You can retry or leave the service unchanged.\n" + root.errorText
      role: "caption"; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight
    }
    Row {
      visible: root.serviceFailed
      width: parent.width
      spacing: 8
      PillButton { width: (parent.width - 8) / 2; filled: true; text: "Close"; onClicked: root.close() }
      PillButton { width: (parent.width - 8) / 2; active: true; text: "Retry service"; onClicked: root.serviceAction(root.failedService, root.failedServiceAction) }
    }
  }
}
