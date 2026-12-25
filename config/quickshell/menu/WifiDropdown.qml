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
  model: networks
  rowDelegate: networkDelegate
  emptyText: Wifi.scanning ? "Scanning…" : "No networks found"
  loading: Wifi.scanning && networks.length === 0
  offlineIcon: "wifi-off"
  offlineTitle: "Wi-Fi is off"
  refreshBusy: Wifi.scanning
  addEnabled: !Wifi.scanning
  errorText: Wifi.errorText
  onToggleRequested: Wifi.toggleRadio()
  onAddRequested: root.openAddPopup({})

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
      subtitle: isBusy ? (Wifi.busyAction === "disconnect" ? "Disconnecting…" : "Connecting…")
        : modelData.open ? "Open" : modelData.saved ? "Saved" : "Secured"
      highlighted: modelData.active
      busy: isBusy
      checked: modelData.active
      enabled: root.radioEnabled && !root.busySsid
      onClicked: root.activate(modelData)
      leading: WifiIcon {
        radioEnabled: root.radioEnabled
        connected: modelData.active
        signal: modelData.signal > 0 ? modelData.signal : -1
        color: modelData.active || isBusy ? Tokens.on_primary_container : Tokens.on_surface_variant
        anchors.centerIn: parent
      }
    }
  }

}
