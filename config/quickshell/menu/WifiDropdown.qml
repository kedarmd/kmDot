import QtQuick
import qs
import "../components"

RadioDropdown {
  id: root
  sockName: "kmdot-wifi-dropdown"
  title: "Wi-Fi"

  // Thin adapter over the Wifi singleton: radio state binds read-only here.
  readonly property var networks: Wifi.networks
  readonly property string busySsid: Wifi.busySsid
  property var pendingNetwork: null

  radioEnabled: Wifi.enabled
  toggleEnabled: true
  statusTitle: !radioEnabled ? "Wi-Fi is off" : loading ? "Looking for networks" : "Wi-Fi is on"
  statusSubtitle: !radioEnabled ? "Turn on to see available networks"
    : loading ? "This can take a few seconds"
    : Wifi.connectedSsid ? "Connected to " + Wifi.connectedSsid : "Not connected"
  sectionLabel: "YOUR NETWORKS"
  model: networks
  rowDelegate: networkDelegate
  emptyText: Wifi.scanning ? "Refreshing available networks..." : "No available networks"
  loading: Wifi.scanning && networks.length === 0
  loadingText: "Scanning nearby networks…"
  offlineIcon: "wifi-off"
  offlineText: "Saved networks will be here when you reconnect."
  errorText: Wifi.errorText
  onToggleRequested: Wifi.toggleRadio()

  headerIcon: WifiIcon { radioEnabled: root.radioEnabled; connected: Wifi.connectedSsid !== ""; font.pixelSize: Tokens.textTitle }

  function refreshItems() {
    Wifi.errorText = ""
    Wifi.scan()
  }

  function openAddPopup(init) {
    const popup = root.scope ? root.scope.wifiAddPopup : null
    if (!popup) return
    popup.begin(init)
    root.openChild(popup)
  }

  function activate(n) {
    if (!root.radioEnabled) return
    const saved = n.saved || Wifi.isSaved(n.ssid)
    if (!n.open && !n.active && !saved) {
      root.openAddPopup({ ssid: n.ssid })
      return
    }
    root.pendingNetwork = Object.assign({}, n, { saved: saved })
    if (n.active) Wifi.disconnect(root.pendingNetwork)
    else Wifi.connect(root.pendingNetwork)
  }

  // A failed secured connect routes to the add popup with the error; a failed
  // disconnect surfaces inline through the bound errorText.
  Connections {
    target: Wifi
    function onEnabledChanged() {
      if (!Wifi.enabled) root.pendingNetwork = null
    }
    function onErrorTextChanged() {
      if (Wifi.errorText === "" || !root.pendingNetwork) return
      const pending = root.pendingNetwork
      root.pendingNetwork = null
      if (pending.active || !root.opened) return
      root.openAddPopup({ ssid: pending.ssid, editing: !!pending.saved, error: Wifi.errorText || "Connection failed" })
    }
  }

  Component {
    id: networkDelegate
    ListCard {
      required property var modelData
      readonly property bool isBusy: root.busySsid === modelData.ssid
      title: modelData.ssid
      subtitle: isBusy ? (Wifi.busyAction === "disconnect" ? "Disconnecting..." : "Connecting...")
        : modelData.active ? "Connected · Secured" : modelData.open ? "Open network" : modelData.saved ? "Saved" : "Secured"
      highlighted: modelData.active
      busy: isBusy
      checked: modelData.active
      enabled: root.radioEnabled && !root.busySsid
      onClicked: root.activate(modelData)
      leading: WifiIcon {
        radioEnabled: root.radioEnabled
        connected: modelData.active
        color: modelData.active || isBusy ? Tokens.on_primary_container : Tokens.on_surface_variant
        anchors.centerIn: parent
      }
    }
  }

  bottomContent: Row {
    width: parent.width
    spacing: 10
    visible: root.radioEnabled
    PillButton {
      width: (parent.width - parent.spacing) / 2
      filled: true
      iconName: "refresh"
      text: Wifi.scanning ? "Scanning…" : "Refresh networks"
      enabled: !Wifi.scanning
      onClicked: Wifi.scan()
    }
    PillButton {
      width: (parent.width - parent.spacing) / 2
      filled: true
      active: true
      glyph: "\uf067"
      text: "Join network"
      enabled: root.radioEnabled && !Wifi.scanning
      onClicked: root.openAddPopup({})
    }
  }
}
