import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Wayland
import qs
import "../menu"

// Owns Wayland session lock, PAM authentication, lock-unlock reveal cover,
// and one-shot login reveal cover. Extracted from shell.qml (SRP).
Scope {
  id: root

  property bool lockRequested: false
  property bool lockRevealVisible: false
  property bool lockRevealCovered: false
  readonly property int lockTransitionDuration: Tokens.reducedMotion ? 0 : 320
  property bool loginRevealVisible: false
  property bool loginRevealCovered: true
  readonly property string loginRevealMarker: Quickshell.env("XDG_RUNTIME_DIR") + "/kmdot-login-reveal"

  property alias lockPassword: lockState.password
  property alias lockError: lockState.error
  readonly property bool lockAuthenticating: lockPam.active
  readonly property bool lockUnlocking: lockState.unlocking

  function submitLockPassword() {
    if (!sessionLock.secure || lockPam.active || !lockState.password.length) return
    lockState.error = false
    lockPam.user = Quickshell.env("USER")
    if (!lockPam.start()) lockState.error = true
  }

  WlSessionLock {
    id: sessionLock
    LockScreenSurface {
      lock: sessionLock
      shell: root
    }
  }

  PamContext {
    id: lockPam
    config: "hyprlock"
    onResponseRequiredChanged: {
      if (lockPam.responseRequired) lockPam.respond(lockState.password)
    }
    onCompleted: result => {
      lockState.password = ""
      if (result === PamResult.Success) {
        lockState.unlocking = true
        root.lockRevealVisible = true
        root.lockRevealCovered = true
        unlockTransitionTimer.restart()
      } else {
        lockState.unlocking = false
        root.lockRevealCovered = false
        root.lockRevealVisible = false
        root.lockRequested = false
        root.lockError = true
      }
    }
  }

  IpcHandler {
    target: "lockscreen"
    function lock(): void {
      if (sessionLock.locked || root.lockRequested) return
      unlockTransitionTimer.stop()
      unlockRevealCleanupTimer.stop()
      root.lockRevealVisible = false
      root.lockRevealCovered = false
      root.lockRequested = true
      root.lockError = false
      lockState.password = ""
      lockState.unlocking = false
      sessionLock.locked = true
    }
    function isLocked(): bool { return sessionLock.locked }
  }

  QtObject {
    id: lockState
    property string password: ""
    property bool error: false
    property bool unlocking: false
  }

  Timer {
    id: unlockTransitionTimer
    interval: root.lockTransitionDuration + 50
    onTriggered: {
      sessionLock.locked = false
      root.lockRequested = false
      lockState.unlocking = false
      unlockRevealHoldTimer.restart()
    }
  }

  Timer {
    id: unlockRevealHoldTimer
    interval: 60
    onTriggered: {
      root.lockRevealCovered = false
      unlockRevealCleanupTimer.restart()
    }
  }

  Timer {
    id: unlockRevealCleanupTimer
    interval: root.lockTransitionDuration + 50
    onTriggered: root.lockRevealVisible = false
  }

  FileView {
    id: loginRevealMarkerFile
    path: root.loginRevealMarker
    printErrors: false
    onLoadFailed: function(error) {
      if (error !== FileViewError.FileNotFound) return
      loginRevealMarkerProc.running = true
      root.loginRevealVisible = true
      loginRevealStartTimer.restart()
    }
  }

  Process {
    id: loginRevealMarkerProc
    command: ["touch", root.loginRevealMarker]
  }

  Timer {
    id: loginRevealStartTimer
    interval: root.lockTransitionDuration > 0 ? 60 : 0
    onTriggered: {
      root.loginRevealCovered = false
      loginRevealCleanupTimer.restart()
    }
  }

  Timer {
    id: loginRevealCleanupTimer
    interval: root.lockTransitionDuration + 50
    onTriggered: root.loginRevealVisible = false
  }

  component RevealCover: Variants {
    property bool shown: false
    property bool covered: false
    property bool animateIn: true
    model: Quickshell.screens
    PanelWindow {
      required property var modelData
      screen: modelData
      visible: shown
      color: "transparent"
      focusable: false
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.exclusionMode: ExclusionMode.Ignore
      anchors { top: true; bottom: true; left: true; right: true }

      Rectangle {
        anchors.fill: parent
        color: Colors.base
        opacity: covered ? 1 : 0
        Behavior on opacity {
          enabled: animateIn
          NumberAnimation {
            duration: root.lockTransitionDuration
            easing.type: Easing.InOutCubic
          }
        }
      }
    }
  }

  RevealCover {
    shown: root.loginRevealVisible
    covered: root.loginRevealCovered
    animateIn: !root.loginRevealCovered
  }

  RevealCover {
    shown: root.lockRevealVisible
    covered: root.lockRevealCovered
  }
}
