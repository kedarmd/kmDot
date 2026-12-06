import QtQuick
import qs
import "../components"

RadioDropdown {
  id: root
  sockName: "kmdot-bluetooth-dropdown"
  title: "Bluetooth"

  // Thin adapter over the BluetoothStore singleton: radio state binds
  // read-only here; this view keeps wording plus activate/forget intent.
  readonly property var devices: BluetoothStore.devices
  readonly property string busyPath: BluetoothStore.busyPath
  readonly property var adapter: BluetoothStore.adapter
  readonly property var connectedDevices: devices.filter(d => d.connected)

  radioEnabled: BluetoothStore.enabled
  toggleEnabled: !!adapter
  statusTitle: radioEnabled ? "Bluetooth is on" : "Bluetooth is off"
  statusSubtitle: radioEnabled ? "Visible while this panel is open" : "Nearby devices are unavailable"
  sectionLabel: "YOUR DEVICES"
  model: devices
  rowDelegate: deviceDelegate
  emptyText: !adapter ? "No Bluetooth adapter" : BluetoothStore.discovering ? "Scanning for devices..." : "No devices found"
  loading: BluetoothStore.discovering && devices.length === 0
  loadingText: "Scanning for devices…"
  offlineIcon: "bluetooth-off"
  offlineText: "Nearby devices are unavailable."
  errorText: BluetoothStore.errorText
  listMaxHeight: 240
  onToggleRequested: BluetoothStore.setEnabled(!radioEnabled)

  headerIcon: R1Icon {
    iconName: !root.radioEnabled ? "bluetooth-off" : root.connectedDevices.length > 0 ? "bluetooth-connected" : "bluetooth-on"
    font.pixelSize: Tokens.textTitle
    color: Colors.primary
  }

  function deviceSubtitle(device) {
    if (root.busyPath === device.path) {
      if (BluetoothStore.busyAction === "disconnect") return "Disconnecting…"
      if (BluetoothStore.busyAction === "pair") return "Pairing…"
      return "Connecting…"
    }
    if (device.connected) {
      return "Connected" + (device.batteryAvailable && device.battery >= 0 ? " · Battery " + device.battery + "%" : "")
    }
    if (device.paired) return "Paired · Not connected"
    if (device.pairing) return "Pairing…"
    return "Available to pair"
  }

  function refreshItems() {
    BluetoothStore.errorText = ""
    BluetoothStore.refresh()
  }

  function activate(item) {
    if (root.radioEnabled) BluetoothStore.activate(item)
  }

  function openedChange() {
    if (!root.opened) {
      BluetoothStore.stopDiscovery()
      return
    }
    BluetoothStore.errorText = ""
    BluetoothStore.refresh()
    BluetoothStore.startDiscovery()
  }

  Component {
    id: deviceDelegate
    ListCard {
      required property var modelData
      readonly property bool isBusy: root.busyPath === modelData.path
      title: modelData.name
      subtitle: root.deviceSubtitle(modelData)
      subtitleColor: modelData.connected ? Colors.success : Tokens.on_surface_variant
      highlighted: modelData.connected
      busy: isBusy
      checked: modelData.connected
      enabled: root.radioEnabled && !root.busyPath
      onClicked: root.activate(modelData)
      leading: R1Icon {
        glyph: modelData.icon
        color: modelData.connected || isBusy ? Tokens.on_primary_container : Tokens.on_surface_variant
        anchors.centerIn: parent
      }
    }
  }

  bottomContent: PillButton {
    width: parent.width
    filled: true
    glyph: "\uf067"
    text: "Pair new device"
    enabled: root.radioEnabled
    onClicked: {
      const popup = root.scope ? root.scope.bluetoothAddPopup : null
      root.openChild(popup)
    }
  }
}
