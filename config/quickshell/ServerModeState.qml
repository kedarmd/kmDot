pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "components/serverstatus.js" as ServerStatus

// Single owner of headless server-mode state and actions. The bar module and
// the dropdown only read from here (one poller, one parser, one error model).
Singleton {
  id: root

  property string mode: "off"
  property string inhibitor: "inactive"
  property string tailscale: "inactive"
  property string tailscaleIp: ""
  property string jellyfin: "inactive"

  property string busyAction: ""        // "mode" | "mode:nosvc" | "service:<name>"
  property string errorText: ""
  property string failedService: ""
  property string failedServiceAction: ""

  readonly property bool on: mode === "on"
  readonly property bool busy: busyAction !== ""
  readonly property bool serviceFailed: errorText !== "" && failedService !== ""
  readonly property string script: "$HOME/.config/kmdot/quickshell/scripts/server-mode.sh"

  // Slow poll while nobody is looking; the dropdown asks for a faster one.
  property bool watching: false

  function refresh() {
    statusProc.exec(["sh", "-c", script + " status"])
  }

  function clearError() {
    errorText = ""
    failedService = ""
  }

  function toggleMode(withServices) {
    clearError()
    busyAction = withServices ? "mode" : "mode:nosvc"
    modeProc.exec(["sh", "-c", script + " " + (on ? "off" : "on") + (withServices ? "" : " --no-services")])
  }

  function serviceAction(name, action) {
    errorText = ""
    busyAction = "service:" + name
    failedService = name
    failedServiceAction = action
    serviceProc.exec(["sh", "-c", script + " service " + name + " " + action])
  }

  Timer {
    interval: root.watching ? 3000 : 2000
    repeat: true
    running: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }

  Process {
    id: statusProc
    stdout: StdioCollector {
      onStreamFinished: {
        const s = ServerStatus.parseServerStatus(String(this.text))
        root.mode = s.mode
        root.inhibitor = s.inhibitor
        root.tailscale = s.tailscale
        root.tailscaleIp = s.tailscaleIp
        root.jellyfin = s.jellyfin
      }
    }
  }

  component Action: Process {
    property string failure: ""
    stderr: StdioCollector {}
    onExited: exitCode => {
      root.busyAction = ""
      if (exitCode !== 0) root.errorText = String(stderr.text).trim() || failure
      root.refresh()
    }
  }
  Action { id: modeProc; failure: "Could not change server mode" }
  Action { id: serviceProc; failure: "Could not change service state" }
}
