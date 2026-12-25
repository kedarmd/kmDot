import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Wayland
import qs
import "../components"

WlSessionLockSurface {
  id: root
  required property var lock
  required property var shell
  color: Colors.base

  readonly property string fontName: "JetBrainsMono Nerd Font Propo"
  property date now: new Date()
  // Keep the secure surface fully present while PAM is checking credentials.
  // Only a confirmed success starts the desktop handoff animation.
  readonly property bool transitionOut: root.shell.lockUnlocking
  // Keep the lockscreen itself steady through unlock. The shell-wide cover
  // performs the only unlock animation so the content and backdrop cannot drift
  // out of sync with each other.
  readonly property real contentOpacity: root.lock.secure ? 1 : 0
  readonly property int transitionDuration: root.shell.lockTransitionDuration
  readonly property bool busy: root.shell.lockAuthenticating || root.transitionOut
  readonly property int hour12: { const h = root.now.getHours() % 12; return h === 0 ? 12 : h }
  readonly property string minuteText: String(root.now.getMinutes()).padStart(2, "0")
  readonly property string meridiem: root.now.getHours() >= 12 ? "PM" : "AM"

  Timer {
    interval: 1000
    repeat: true
    running: true
    onTriggered: root.now = new Date()
  }

  Image {
    anchors.fill: parent
    source: "file:///var/tmp/kmdot-current.png"
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
    opacity: root.contentOpacity
    Behavior on opacity {
      NumberAnimation { duration: root.transitionDuration; easing.type: Easing.InOutCubic }
    }
  }
  Rectangle {
    anchors.fill: parent
    color: Colors.scrim
    opacity: root.contentOpacity
    Behavior on opacity {
      NumberAnimation { duration: root.transitionDuration; easing.type: Easing.InOutCubic }
    }
  }

  // Brand mark, 12-hour clock, date and credential field share one centered column.
  Column {
    id: stack
    anchors.centerIn: parent
    width: Math.min(360, parent.width - 32)
    spacing: 0
    opacity: root.contentOpacity
    Behavior on opacity {
      NumberAnimation { duration: root.transitionDuration; easing.type: Easing.InOutCubic }
    }

    KmdotMark {
      anchors.horizontalCenter: parent.horizontalCenter
      width: 36
      height: 36
      primary: Colors.primary
      accent: Colors.primary_alt
    }
    Item { width: 1; height: 24 }

    Row {
      anchors.horizontalCenter: parent.horizontalCenter
      spacing: 10
      Text {
        id: clockTime
        text: root.hour12 + ":" + root.minuteText
        color: Colors.text
        font.family: root.fontName
        font.pixelSize: 96
        font.weight: Font.DemiBold
      }
      Text {
        anchors.baseline: clockTime.baseline
        text: root.meridiem
        color: Colors.text_alt
        font.family: root.fontName
        font.pixelSize: 22
        font.weight: Font.Medium
      }
    }
    Text {
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      text: Qt.formatDateTime(root.now, "dddd · d MMMM")
      color: Colors.text_alt
      font.family: root.fontName
      font.pixelSize: 14
    }
    Item { width: 1; height: 48 }

    Rectangle {
      anchors.horizontalCenter: parent.horizontalCenter
      width: Math.min(320, parent.width)
      height: 48
      radius: 12
      color: Colors.surface
      border.width: password.activeFocus || root.shell.lockError ? 2 : 1
      border.color: root.shell.lockError ? Colors.error : password.activeFocus ? Colors.focus : Colors.outline_variant
      opacity: root.busy ? 0.6 : 1
      clip: true

      Controls.TextField {
        id: password
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        selectionColor: Colors.text_selection
        selectedTextColor: Colors.on_text_selection
        cursorDelegate: Rectangle { width: 2; height: password.cursorRectangle.height; color: Colors.cursor }
        focus: root.lock.secure
        enabled: root.lock.secure && !root.shell.lockAuthenticating && !root.transitionOut
        color: Colors.text
        placeholderText: root.busy ? "Unlocking…" : "Password"
        placeholderTextColor: Colors.text_alt
        horizontalAlignment: TextInput.AlignHCenter
        leftPadding: 0
        rightPadding: 0
        topPadding: 0
        bottomPadding: 0
        background: Item { }

        font.family: root.fontName
        font.pixelSize: 16
        // QML's default password bullet has very little side bearing.
        font.letterSpacing: 4
        verticalAlignment: TextInput.AlignVCenter
        echoMode: TextInput.Password
        clip: true
        onTextChanged: root.shell.lockPassword = text
        Keys.onReturnPressed: root.shell.submitLockPassword()
        Keys.onEnterPressed: root.shell.submitLockPassword()
      }
    }

    Text {
      width: parent.width
      topPadding: 12
      horizontalAlignment: Text.AlignHCenter
      visible: root.shell.lockError
      text: "Incorrect password"
      color: Tokens.errorText
      font.family: root.fontName
      font.pixelSize: 12
    }
  }

  // Quiet edge actions: icons only, tint on hover.
  Row {
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 40
    spacing: 40
    opacity: root.contentOpacity

    Repeater {
      model: [
        { label: "Shut down", icon: "power", command: ["systemctl", "poweroff"] },
        { label: "Restart", icon: "refresh", command: ["systemctl", "reboot"] },
        { label: "Suspend", icon: "moon", command: ["systemctl", "suspend"] }
      ]
      delegate: Item {
        required property var modelData
        width: 32
        height: 32
        R1Icon {
          anchors.centerIn: parent
          width: 20; height: 20
          iconName: modelData.icon
          font.pixelSize: 20
          color: actionMouse.containsMouse ? Colors.text : Colors.text_alt
        }
        MouseArea {
          id: actionMouse
          anchors.fill: parent
          anchors.margins: -8
          hoverEnabled: true
          enabled: !root.transitionOut
          cursorShape: Qt.PointingHandCursor
          onClicked: Quickshell.execDetached(modelData.command)
        }
        Controls.ToolTip.visible: actionMouse.containsMouse
        Controls.ToolTip.text: modelData.label
        Controls.ToolTip.delay: 400
      }
    }
  }

  Connections {
    target: root.shell
    function onLockPasswordChanged() {
      if (password.text !== root.shell.lockPassword)
        password.text = root.shell.lockPassword
    }
    function onLockErrorChanged() {
      if (root.shell.lockError) password.text = ""
    }
  }

  Component.onCompleted: password.forceActiveFocus()
}
