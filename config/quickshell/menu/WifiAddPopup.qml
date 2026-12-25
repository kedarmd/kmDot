import QtQuick
import Quickshell.Io
import qs
import "../components"

PopupBase {
  id: root
  title: "Add Wi-Fi connection"
  cardWidth: 424
  cardRadius: 20
  cardBorderWidth: 1
  cardBorderColor: Colors.outline_variant
  cardMinHeight: 0
  socketEnabled: false
  focusItem: root.enteringSsid ? ssidInput : passwordInput

  property string ssid: ""
  property string password: ""
  property bool enteringSsid: false
  property bool editingExisting: false
  property bool busy: false
  property string resultText: ""
  property bool failed: false
  // Injected by the opening surface: back/success navigation returns here
  // without coupling this form to a specific dropdown instance.
  property var returnPopup: null
  // Thin adapter over the Wifi singleton (issue #61): the radio gate binds
  // the store directly; the ssid/password fields plus connect intent stay here.
  readonly property bool radioAllowed: Wifi.enabled

  function connect() {
    if (!root.radioAllowed || !root.ssid.trim() || root.busy) return
    root.busy = true
    root.failed = false
    root.resultText = "Connecting..."
    // The store declines (false) when a password is required but none was
    // given — surface it as validation instead of hanging on "Connecting...".
    if (!Wifi.connect({ ssid: root.ssid.trim(), open: false, saved: root.editingExisting }, root.password)) {
      root.busy = false
      root.failed = true
      root.resultText = "Enter a password"
    }
  }

  function openedChange() {
    if (root.opened) {
      root.enteringSsid = root.ssid.trim() === ""
      if (!root.enteringSsid) passwordInput.forceActiveFocus()
      else ssidInput.forceActiveFocus()
    }
    else Wifi.errorText = ""
  }

  // Reset the form for a new attempt. init: { ssid, editing, error }.
  function begin(init) {
    root.ssid = init.ssid || ""
    root.password = ""
    root.editingExisting = !!init.editing
    root.failed = !!init.error
    root.resultText = init.error || ""
  }

  function goBack() {
    root.close()
    if (root.returnPopup) {
      Wifi.errorText = ""
      root.returnPopup.open()
    }
  }

  // Completion settles through the store (order is load-bearing: errorText
  // lands before busySsid clears, so a failure stays open with the error
  // while only the silent success path navigates back).
  Connections {
    target: Wifi
    function onEnabledChanged() {
      // Wi-Fi switched off while the password popup is open → close it.
      if (!Wifi.enabled && root.opened) root.close()
    }
    function onErrorTextChanged() {
      if (!root.busy || Wifi.errorText === "" || !root.opened) return
      if (Wifi.busySsid !== root.ssid.trim()) return
      root.busy = false
      root.failed = true
      root.resultText = Wifi.errorText
    }
    function onBusySsidChanged() {
      if (!root.busy || Wifi.busySsid !== "" || Wifi.errorText !== "" || !root.opened) return
      root.busy = false
      root.goBack()
    }
  }

  Column {
    width: parent.width; spacing: 16
    PopupHeader {
      title: "Join network"
      icon: R1Icon { iconName: "wifi"; font.pixelSize: Tokens.textTitle; color: Colors.primary }
    }

    Column {
      visible: root.enteringSsid
      width: parent.width; spacing: 6
      Label { role: "caption"; text: "Network name" }
      Rectangle {
        width: parent.width; height: 40; radius: 8; color: Colors.surface_alt
        border.width: ssidInput.activeFocus ? 2 : 1; border.color: ssidInput.activeFocus ? Colors.focus : Colors.outline_variant
        TextInput {
          id: ssidInput
          anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
          verticalAlignment: TextInput.AlignVCenter
          selectionColor: Colors.text_selection; selectedTextColor: Colors.on_text_selection
          cursorDelegate: Rectangle { width: 2; height: ssidInput.cursorRectangle.height; color: Colors.cursor }
          text: root.ssid; color: Colors.text; font.family: Tokens.fontUi; font.pixelSize: Tokens.textBody
          onTextChanged: root.ssid = text
        }
      }
    }

    Column {
      width: parent.width; spacing: 6
      Label { role: "caption"; text: root.enteringSsid ? "Password" : root.ssid; elide: Text.ElideRight; width: parent.width }
      Rectangle {
        width: parent.width; height: 40; radius: 8; color: Colors.surface_alt
        border.width: root.failed || passwordInput.activeFocus ? 2 : 1
        border.color: root.failed ? Colors.error : passwordInput.activeFocus ? Colors.focus : Colors.outline_variant
        TextInput {
          id: passwordInput
          anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
          verticalAlignment: TextInput.AlignVCenter
          selectionColor: Colors.text_selection; selectedTextColor: Colors.on_text_selection
          cursorDelegate: Rectangle { width: 2; height: passwordInput.cursorRectangle.height; color: Colors.cursor }
          echoMode: TextInput.Password; text: root.password; color: Colors.text
          font.family: Tokens.fontUi; font.pixelSize: Tokens.textBody
          onTextChanged: root.password = text
          onAccepted: root.connect()
        }
      }
    }

    Label { role: "error"; visible: root.failed && root.resultText !== ""; width: parent.width; text: root.resultText; wrapMode: Text.Wrap }
  }
  bottomContent: Row {
    width: parent.width; height: 34; spacing: 8
    PillButton { width: (parent.width - 8) / 2; height: 34; filled: true; text: "Cancel"; enabled: !root.busy; onClicked: root.goBack() }
    PillButton { width: (parent.width - 8) / 2; height: 34; active: true; text: root.busy ? "Connecting…" : root.failed ? "Try again" : "Connect"; enabled: root.radioAllowed && !root.busy && root.ssid.trim() !== "" && (root.editingExisting || root.password !== ""); onClicked: root.connect() }
  }
}
