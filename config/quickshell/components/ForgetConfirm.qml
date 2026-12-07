import QtQuick

// Shared "forget" flow for launchers: close the launcher, ask the shell's
// ConfirmPopup, then reopen the launcher and report the confirmed key.
// Usage: ForgetConfirm { launcher: root; onForgotten: key => Store.forget(key) }
//        ... forget.ask(item.ssid, "Forget Wi-Fi network", "Forget ...?")
Item {
  id: forget

  required property var launcher
  property string pendingKey: ""
  signal forgotten(string key)

  function ask(key, title, body) {
    const popup = forget.launcher.scope ? forget.launcher.scope.confirmPopup : null
    if (!popup) return
    forget.pendingKey = key
    forget.launcher.closeLauncher()
    popup.anchorX = -1
    popup.ask(title, body)
  }

  Connections {
    target: forget.launcher.scope ? forget.launcher.scope.confirmPopup : null
    function onConfirmed() {
      if (!forget.pendingKey) return
      const key = forget.pendingKey
      forget.pendingKey = ""
      forget.forgotten(key)
      forget.launcher.openLauncher()
    }
    function onCancelled() {
      if (!forget.pendingKey) return
      forget.pendingKey = ""
      forget.launcher.openLauncher()
    }
  }
}
