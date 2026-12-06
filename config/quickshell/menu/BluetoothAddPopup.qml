import QtQuick
import qs
import "../components"

PopupBase {
  id: root
  title: "Pair Bluetooth device"
  cardWidth: 424
  cardMinHeight: 0
  cardRadius: 20
  cardBorderWidth: 1
  cardBorderColor: Colors.outline_variant
  socketEnabled: false

  // Thin adapter over the BluetoothStore singleton (issue #61): the device
  // list, busy state, and errors bind the store directly; this view keeps
  // the list rendering plus pair intent only.
  readonly property var devices: BluetoothStore.devices
  readonly property string busyPath: BluetoothStore.busyPath
  readonly property string busyAction: BluetoothStore.busyAction
  readonly property string errorText: BluetoothStore.errorText
  readonly property bool discovering: BluetoothStore.discovering
  readonly property bool radioAllowed: BluetoothStore.enabled
  readonly property var pairableDevices: root.devices.filter(d => !d.paired)
  // Injected by the opening surface: back navigation returns here without
  // coupling this form to a specific dropdown instance.
  property var returnPopup: null

  readonly property string statusText: {
    if (root.busyPath !== "") {
      const entry = root.devices.find(function(e) { return e.path === root.busyPath })
      const name = entry ? entry.name : "device"
      if (root.busyAction === "connect") return "Connecting to " + name + "..."
      return "Pairing with " + name + "..."
    }
    return root.errorText
  }

  function refreshItems() {
    BluetoothStore.refresh()
    if (root.radioAllowed) BluetoothStore.startDiscovery()
  }
  function activate(entry) {
    if (!root.radioAllowed) return
    BluetoothStore.activate(entry)
  }
  function goBack() {
    root.close()
    if (root.returnPopup) root.returnPopup.open()
  }
  function openedChange() {
    if (root.opened) {
      // Never pair into a powered-off adapter: bounce straight back out.
      if (!root.radioAllowed) { root.close(); return }
      BluetoothStore.errorText = ""
      root.refreshItems()
      return
    }
    BluetoothStore.stopDiscovery()
  }

  Connections {
    target: BluetoothStore
    function onEnabledChanged() {
      // Bluetooth switched off while the pairing popup is open → close it.
      if (!BluetoothStore.enabled && root.opened) root.close()
    }
  }

  Column {
    width: parent.width
    spacing: 12
    PopupHeader {
      title: "Pair a device"
      role: "heading"
      icon: R1Icon { glyph: "󰂯"; font.pixelSize: Tokens.textHeading; color: Colors.primary }
    }
    Label { width: parent.width; text: "Choose a nearby device to start pairing."; role: "caption"; wrapMode: Text.Wrap }
    Label { text: root.discovering ? "DISCOVERING NEARBY DEVICES" : "NEARBY DEVICES"; role: "section" }
    ScrollList {
      maxHeight: 176
      Repeater {
        model: root.pairableDevices
        delegate: ListCard {
          required property var modelData
          readonly property bool isBusy: root.busyPath === modelData.path
          title: modelData.name || "Unknown device"
          subtitle: isBusy ? root.statusText : "Ready to pair"
          busy: isBusy
          enabled: root.radioAllowed && !root.busyPath
          onClicked: root.activate(modelData)
          leading: R1Icon { glyph: modelData.icon; color: isBusy ? Tokens.on_primary_container : Tokens.on_surface_variant; anchors.centerIn: parent }
        }
      }
      Label { visible: root.pairableDevices.length === 0; text: root.discovering ? "Scanning for devices…" : "No nearby devices found"; role: "hint" }
    }
    Label { visible: root.errorText !== ""; width: parent.width; text: root.errorText; role: "error" }
    Label { width: parent.width; text: "You may be asked to confirm a PIN or passkey."; role: "caption"; wrapMode: Text.Wrap }
  }
}
