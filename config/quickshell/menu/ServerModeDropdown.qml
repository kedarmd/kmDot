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
    { name: "Tailscale", service: "tailscale", state: srv.tailscale, detail: srv.tailscaleIp || "", icon: "globe" },
    { name: "Jellyfin", service: "jellyfin", state: srv.jellyfin, detail: "", icon: "play-circle-outline" }
  ]

  Column {
    width: parent.width
    spacing: 16

    // ---- normal view ----
    Item {
      visible: !root.serviceFailed
      width: parent.width
      height: 32
      PopupHeader { title: "Server mode"; icon: R1Icon { glyph: "\uf233"; font.pixelSize: Tokens.textTitle; color: Colors.primary }
        width: implicitWidth; anchors.verticalCenter: parent.verticalCenter
      }
      ToggleSwitch {
        anchors { right: parent.right; rightMargin: 36; verticalCenter: parent.verticalCenter }
        checked: root.on
        enabled: !root.busy
        onToggled: srv.toggleMode(false)
      }
    }
    PopupHeader { visible: root.serviceFailed; title: "Server mode"; icon: R1Icon { glyph: "\uf233"; font.pixelSize: Tokens.textTitle; color: Colors.primary } }

    Label {
      visible: !root.serviceFailed && root.on
      text: "Sleep " + (srv.inhibitor === "active" ? "blocked" : "allowed")
      role: "caption"
    }

    Column {
      visible: !root.serviceFailed
      width: parent.width
      spacing: 8
      Item {
        width: parent.width
        height: 34
        Label { text: "SERVICES"; role: "section"; anchors.verticalCenter: parent.verticalCenter }
        PillButton {
          anchors { right: parent.right; verticalCenter: parent.verticalCenter }
          filled: true; enabled: !root.busy
          textSize: 13
          text: srv.busyAction === "mode" ? "Working…" : root.on ? "Turn off + services" : "Turn on + services"
          onClicked: srv.toggleMode(true)
        }
      }
      Repeater {
        model: root.serviceFailed ? [] : root.services
        delegate: ListCard {
          required property var modelData
          title: modelData.name
          subtitle: modelData.detail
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
    }
    Label { visible: !root.serviceFailed && !!srv.errorText; width: parent.width; text: srv.errorText; role: "error"; wrapMode: Text.Wrap }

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
      text: srv.errorText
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
