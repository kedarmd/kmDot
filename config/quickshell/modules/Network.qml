import QtQuick
import Quickshell.Networking
import qs
import "../components"

BarModule {
  id: root
  sock: "kmdot-wifi-dropdown"

  function wifiDevice() {
    for (const d of Networking.devices.values) {
      if (d.type === DeviceType.Wifi) return d
    }
    return null
  }

  function connectedWifi() {
    var dev = wifiDevice()
    if (!dev) return null
    for (const n of dev.networks.values) {
      if (n.connected) return n
    }
    return null
  }

  function wiredConnected() {
    for (const d of Networking.devices.values) {
      if (d.type === DeviceType.Wired && d.connected) return true
    }
    return false
  }

  readonly property var net: connectedWifi()
  readonly property bool disabled: !Networking.wifiHardwareEnabled || !Networking.wifiEnabled
  readonly property bool connected: !!net || wiredConnected()

  readonly property int signalPercent: {
    if (!net) return -1
    if (typeof net.signalStrength === "number" && net.signalStrength > 0)
      return Math.round(net.signalStrength <= 1 ? net.signalStrength * 100 : net.signalStrength)
    for (const n of Wifi.networks) {
      if (n.active && n.signal > 0) return n.signal
    }
    return -1
  }

  tooltipText: connected
    ? ("Connected to: " + (net ? net.name + (signalPercent > 0 ? " (" + signalPercent + "%)" : "") : "Wired Connection"))
    : (disabled ? "Wi-Fi disabled" : "Wi-Fi on · Not connected")

  glyph: ""
  iconName: {
    // A wired link remains the active network path even when the Wi-Fi radio
    // is disabled; don't show the Wi-Fi-off marker for an Ethernet connection.
    if (wiredConnected()) return "ethernet"
    if (disabled) return "wifi-off"
    if (net) {
      if (signalPercent >= 70) return "wifi-connected-high"
      if (signalPercent >= 40) return "wifi-connected-medium"
      if (signalPercent >= 0) return "wifi-connected-low"
      return "wifi"
    }
    return "wifi-on"
  }
  active: false
  iconForeground: root.connected ? Colors.text : Colors.text_alt
  fill: Tokens.primaryContainer
  on_color: Tokens.on_primary_container
  dimmed: disabled
}
