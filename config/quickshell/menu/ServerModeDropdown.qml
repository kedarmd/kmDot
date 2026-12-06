import QtQuick
import qs
import "../components"

PopupBase {
  id: root
  sockName: "kmdot-server"
  cardWidth: 424
  cardRadius: 20
  cardBorderWidth: 1
  cardBorderColor: Colors.outline_variant
  cardMinHeight: 0

  readonly property var srv: ServerModeState
  readonly property bool on: srv.on
  readonly property bool busy: srv.busy
  readonly property bool serviceFailed: srv.serviceFailed

  function refreshItems() {
    srv.clearError()
    srv.refresh()
  }

  function openedChange() { srv.watching = root.opened }

  readonly property var services: [
    { name: "Tailscale", service: "tailscale", state: srv.tailscale, detail: srv.tailscaleIp || "Private network", icon: "globe" },
    { name: "Jellyfin", service: "jellyfin", state: srv.jellyfin, detail: "Media server", icon: "play-circle-outline" }
  ]

  Column {
    width: parent.width
    spacing: 12

    PopupHeader { title: "Server mode"; icon: R1Icon { glyph: "\uf233"; font.pixelSize: Tokens.textTitle } }

    // ---- normal view ----
    SettingToggleRow {
      visible: !root.serviceFailed
      title: "Keep the laptop available"
      subtitle: "Sleep " + (srv.inhibitor === "active" ? "blocked" : "allowed") + " · Screen follows idle"
      checked: root.on
      toggleEnabled: !root.busy
      onToggled: srv.toggleMode(false)
    }
    Row {
      visible: !root.serviceFailed
      width: parent.width
      spacing: 8
      PillButton {
        width: 224; filled: true; active: true; enabled: !root.busy
        text: srv.busyAction === "mode" ? "Working…" : root.on ? "Turn off + services" : "Turn on + services"
        onClicked: srv.toggleMode(true)
      }
      PillButton {
        width: parent.width - 232; filled: true; enabled: !root.busy
        text: srv.busyAction === "mode:nosvc" ? "Working…" : "Mode only"
        onClicked: srv.toggleMode(false)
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
          text: srv.busyAction === "service:" + modelData.service ? "…" : modelData.state === "active" ? "Stop" : "Start"
          onClicked: srv.serviceAction(modelData.service, modelData.state === "active" ? "stop" : "start")
        }
      }
    }
    ListCard {
      visible: !root.serviceFailed
      title: "Sleep is " + (srv.inhibitor === "active" ? "blocked" : "allowed")
      subtitle: "Battery safeguards stay active"
      leading: R1Icon { glyph: srv.inhibitor === "active" ? "\uf023" : "\uf09c"; font.pixelSize: Tokens.textHeading; anchors.centerIn: parent }
    }
    Label { visible: !root.serviceFailed && !!srv.errorText; width: parent.width; text: srv.errorText; role: "error" }

    // ---- service failure view ----
    Label {
      visible: root.serviceFailed
      width: parent.width
      text: "Couldn't " + srv.failedServiceAction + " " + (srv.failedService === "jellyfin" ? "Jellyfin" : "Tailscale")
      role: "heading"; color: Tokens.errorText; wrapMode: Text.WordWrap
    }
    Label {
      visible: root.serviceFailed
      width: parent.width
      text: "Server mode is still " + (root.on ? "on" : "off") + ". You can retry or leave the service unchanged.\n" + srv.errorText
      role: "caption"; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight
    }
    Row {
      visible: root.serviceFailed
      width: parent.width
      spacing: 8
      PillButton { width: (parent.width - 8) / 2; filled: true; text: "Close"; onClicked: root.close() }
      PillButton { width: (parent.width - 8) / 2; active: true; text: "Retry service"; onClicked: srv.serviceAction(srv.failedService, srv.failedServiceAction) }
    }
  }
}
