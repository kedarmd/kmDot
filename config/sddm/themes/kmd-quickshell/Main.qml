import QtQuick 2.15
import QtQuick.Shapes
import QtQuick.Controls 2.15 as Controls
import SddmComponents 2.0

Rectangle {
  id: root
  width: 1920
  height: 1080
  color: config.base || "#16161e"

  property color baseColor: config.base || "#16161e"
  property color surfaceColor: config.surface || "#1a1b26"
  property color elevatedColor: config.surface_alt || "#292e42"
  property color textColor: config.text || "#c0caf5"
  property color secondaryColor: config.text_alt || "#a9b1d6"
  property color borderColor: config.outline_variant || config.border || "#3b4261"
  property color primaryColor: config.primary || "#7aa2f7"
  property color primaryAltColor: config.primary_alt || primaryColor
  property color errorColor: config.error || "#f7768e"
  property color selectionColor: config.text_selection || "#283457"
  property color selectedTextColor: config.on_text_selection || textColor
  property color cursorColor: config.cursor || textColor
  property string fontName: config.fontFamily || "JetBrainsMono Nerd Font Propo"
  property string errorMessage: ""
  property bool showError: false
  property bool authenticating: false
  property bool signingOut: false
  readonly property int loginTransitionDuration: 320
  property string selectedUser: userModel.lastUser || ""
  property int rememberedSession: sessionModel.lastIndex
  property date now: new Date()
  readonly property int hour12: { const h = root.now.getHours() % 12; return h === 0 ? 12 : h }
  readonly property string minuteText: String(root.now.getMinutes()).padStart(2, "0")
  readonly property string meridiem: root.now.getHours() >= 12 ? "PM" : "AM"

  TextConstants { id: textConstants }

  Image {
    anchors.fill: parent
    source: Qt.resolvedUrl(config.background || "/var/tmp/kmdot-current.png")
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
  }
  Rectangle {
    anchors.fill: parent
    color: baseColor
    opacity: 0.6
  }

  // Brand mark, 12-hour clock, date and credential field share one centered column.
  Column {
    id: stack
    anchors.centerIn: parent
    width: Math.min(360, parent.width - 32)
    spacing: 0

    // Draw the KMD. mark as paths so Qt antialiases it cleanly at the greeter's scale.
    Item {
      anchors.horizontalCenter: parent.horizontalCenter
      width: 36
      height: 36

      Shape {
        width: 24
        height: 24
        scale: parent.width / width
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
          fillColor: "transparent"
          strokeColor: root.primaryColor
          strokeWidth: 1.8
          capStyle: ShapePath.RoundCap
          joinStyle: ShapePath.RoundJoin
          PathSvg { path: "M2 5V19M2 12L7.5 5M7.5 19V5L11 10L14.5 5V19M2 12L7.5 19M14.5 5H17L19 8V16L17 19H14.5" }
        }
        ShapePath {
          fillColor: root.primaryAltColor
          strokeWidth: -1
          PathAngleArc {
            centerX: 22
            centerY: 18
            radiusX: 1.5
            radiusY: 1.5
            sweepAngle: 360
          }
        }
      }
    }
    Item { width: 1; height: 24 }

    Row {
      anchors.horizontalCenter: parent.horizontalCenter
      spacing: 10
      Text {
        id: clockTime
        text: root.hour12 + ":" + root.minuteText
        color: root.textColor
        font.family: root.fontName
        font.pixelSize: 96
        font.weight: Font.DemiBold
      }
      Text {
        anchors.baseline: clockTime.baseline
        text: root.meridiem
        color: root.secondaryColor
        font.family: root.fontName
        font.pixelSize: 22
        font.weight: Font.Medium
      }
    }
    Text {
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      text: Qt.formatDateTime(root.now, "dddd · d MMMM")
      color: root.secondaryColor
      font.family: root.fontName
      font.pixelSize: 14
    }
    Item { width: 1; height: 48 }

    Rectangle {
      anchors.horizontalCenter: parent.horizontalCenter
      width: Math.min(320, parent.width)
      height: 48
      radius: 12
      color: root.surfaceColor
      border.width: password.activeFocus || root.showError ? 2 : 1
      border.color: root.showError ? root.errorColor : password.activeFocus ? root.primaryColor : root.borderColor
      opacity: root.authenticating ? 0.6 : 1
      clip: true

      Controls.TextField {
        id: password
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        selectionColor: root.selectionColor
        selectedTextColor: root.selectedTextColor
        cursorDelegate: Rectangle { width: 2; height: password.cursorRectangle.height; color: root.cursorColor }
        focus: true
        enabled: !root.authenticating
        color: root.textColor
        placeholderText: root.authenticating ? "Signing in…" : "Password"
        placeholderTextColor: root.secondaryColor
        horizontalAlignment: TextInput.AlignHCenter
        verticalAlignment: TextInput.AlignVCenter
        leftPadding: 0
        rightPadding: 0
        topPadding: 0
        bottomPadding: 0
        background: Item { }
        font.family: root.fontName
        font.pixelSize: 16
        font.letterSpacing: 4
        echoMode: TextInput.Password
        clip: true
        onTextChanged: if (root.showError) root.showError = false
        Keys.onReturnPressed: root.login()
        Keys.onEnterPressed: root.login()
      }
    }

    Text {
      width: parent.width
      topPadding: 12
      horizontalAlignment: Text.AlignHCenter
      visible: root.showError
      text: root.errorMessage
      color: root.errorColor
      font.family: root.fontName
      font.pixelSize: 12
    }
  }

  // Quiet bottom-left user picker.
  Controls.ComboBox {
    id: userCombo
    anchors.left: parent.left
    anchors.bottom: parent.bottom
    anchors.leftMargin: 40
    anchors.bottomMargin: 40
    width: Math.min(200, Math.max(132, userDisplay.implicitWidth + 56))
    height: 36
    model: userModel
    textRole: "name"
    currentIndex: Math.max(0, userModel.lastIndex)
    onActivated: root.selectedUser = root.userNameAt(currentIndex)
    Keys.onEscapePressed: {
      userCombo.popup.close()
      password.forceActiveFocus()
    }
    background: Rectangle {
      radius: 8
      color: userCombo.hovered || userCombo.popup.visible ? root.elevatedColor : root.surfaceColor
      border.width: userCombo.activeFocus ? 2 : 1
      border.color: userCombo.activeFocus ? root.primaryColor : root.borderColor
    }
    contentItem: Text {
      id: userDisplay
      leftPadding: 12
      rightPadding: 32
      text: userCombo.displayText
      color: root.textColor
      font.family: root.fontName
      font.pixelSize: 13
      verticalAlignment: Text.AlignVCenter
      elide: Text.ElideRight
    }
    indicator: Image {
      anchors.right: parent.right
      anchors.rightMargin: 10
      anchors.verticalCenter: parent.verticalCenter
      width: 16; height: 16
      source: root.iconData("chevron-up", root.secondaryColor)
    }
    popup: Controls.Popup {
      y: -height - 8
      width: Math.max(userCombo.width, 180)
      height: Math.min(contentHeight, 240)
      padding: 4
      contentItem: ListView {
        clip: true
        implicitHeight: contentHeight
        model: userModel
        currentIndex: userCombo.highlightedIndex
        delegate: Controls.ItemDelegate {
          required property int index
          required property string name
          width: ListView.view.width
          text: name
          highlighted: index === userCombo.highlightedIndex
          onClicked: {
            userCombo.currentIndex = index
            root.selectedUser = root.userNameAt(index)
            userCombo.popup.close()
            password.forceActiveFocus()
          }
          contentItem: Text {
            text: parent.text
            color: root.textColor
            font.family: root.fontName
            font.pixelSize: 13
            verticalAlignment: Text.AlignVCenter
          }
          background: Rectangle { radius: 6; color: parent.highlighted ? root.elevatedColor : "transparent" }
        }
        Controls.ScrollIndicator.vertical: Controls.ScrollIndicator { }
      }
      background: Rectangle { radius: 10; color: root.surfaceColor; border.color: root.borderColor; border.width: 1 }
    }
  }

  // Quiet bottom-center power actions: icons only, tint on hover.
  Row {
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: 40
    spacing: 40
    Repeater {
      model: [
        { label: "Shut down", icon: "power", action: "powerOff" },
        { label: "Restart", icon: "refresh", action: "reboot" },
        { label: "Suspend", icon: "moon", action: "suspend" }
      ]
      delegate: Item {
        required property var modelData
        width: 32
        height: 32
        Image {
          anchors.centerIn: parent
          width: 20; height: 20
          source: root.iconData(modelData.icon, powerMouse.containsMouse ? root.textColor : root.secondaryColor)
        }
        MouseArea {
          id: powerMouse
          anchors.fill: parent
          anchors.margins: -8
          hoverEnabled: true
          enabled: !root.signingOut
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            if (modelData.action === "powerOff") sddm.powerOff()
            else if (modelData.action === "reboot") sddm.reboot()
            else sddm.suspend()
          }
        }
        Controls.ToolTip.visible: powerMouse.containsMouse
        Controls.ToolTip.text: modelData.label
        Controls.ToolTip.delay: 400
      }
    }
  }

  // Quiet bottom-right session picker.
  Controls.ComboBox {
    id: sessionCombo
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    anchors.rightMargin: 40
    anchors.bottomMargin: 40
    width: Math.min(220, Math.max(140, sessionDisplay.implicitWidth + 56))
    height: 36
    model: sessionModel
    textRole: "name"
    currentIndex: root.rememberedSession
    onActivated: root.rememberedSession = currentIndex
    Keys.onEscapePressed: {
      sessionCombo.popup.close()
      password.forceActiveFocus()
    }
    background: Rectangle {
      radius: 8
      color: sessionCombo.hovered || sessionCombo.popup.visible ? root.elevatedColor : root.surfaceColor
      border.width: sessionCombo.activeFocus ? 2 : 1
      border.color: sessionCombo.activeFocus ? root.primaryColor : root.borderColor
    }
    contentItem: Text {
      id: sessionDisplay
      leftPadding: 12
      rightPadding: 32
      text: sessionCombo.displayText
      color: root.textColor
      font.family: root.fontName
      font.pixelSize: 13
      verticalAlignment: Text.AlignVCenter
      elide: Text.ElideRight
    }
    indicator: Image {
      anchors.right: parent.right
      anchors.rightMargin: 10
      anchors.verticalCenter: parent.verticalCenter
      width: 16; height: 16
      source: root.iconData("chevron-up", root.secondaryColor)
    }
    popup: Controls.Popup {
      y: -height - 8
      width: Math.max(sessionCombo.width, 200)
      height: Math.min(contentHeight, 240)
      padding: 4
      contentItem: ListView {
        clip: true
        implicitHeight: contentHeight
        model: sessionModel
        currentIndex: sessionCombo.highlightedIndex
        delegate: Controls.ItemDelegate {
          required property int index
          required property string name
          width: ListView.view.width
          text: name
          highlighted: index === sessionCombo.highlightedIndex
          onClicked: {
            sessionCombo.currentIndex = index
            root.rememberedSession = index
            sessionCombo.popup.close()
            password.forceActiveFocus()
          }
          contentItem: Text {
            text: parent.text
            color: root.textColor
            font.family: root.fontName
            font.pixelSize: 13
            verticalAlignment: Text.AlignVCenter
          }
          background: Rectangle { radius: 6; color: parent.highlighted ? root.elevatedColor : "transparent" }
        }
        Controls.ScrollIndicator.vertical: Controls.ScrollIndicator { }
      }
      background: Rectangle { radius: 10; color: root.surfaceColor; border.color: root.borderColor; border.width: 1 }
    }
  }

  Timer {
    interval: 1000
    repeat: true
    running: true
    onTriggered: root.now = new Date()
  }

  // SDDM closes the greeter as soon as login succeeds, so begin the cover
  // before submitting credentials. On failure it reverses cleanly; on success
  // the desktop's startup cover continues the handoff from the same base.
  Timer {
    id: loginSubmitTimer
    interval: root.loginTransitionDuration
    onTriggered: sddm.login(root.selectedUser, password.text, root.rememberedSession)
  }

  Rectangle {
    z: 100
    anchors.fill: parent
    color: root.baseColor
    opacity: root.signingOut ? 1 : 0
    Behavior on opacity {
      NumberAnimation { duration: root.loginTransitionDuration; easing.type: Easing.InOutCubic }
    }
    MouseArea {
      anchors.fill: parent
      enabled: root.signingOut
    }
  }

  function userNameAt(index) {
    return userCombo.textAt(index)
  }
  function login() {
    if (authenticating || !selectedUser || !password.text) return
    authenticating = true
    showError = false
    signingOut = true
    loginSubmitTimer.start()
  }
  function iconData(name, color) {
    const paths = {
      power: "M12 2v10 M7 4.8a9 9 0 1 0 10 0",
      refresh: "M20 8a8 8 0 0 0-13.7-3L4 7 M4 2v5h5 M4 16a8 8 0 0 0 13.7 3L20 17 M20 22v-5h-5",
      moon: "M20.985 12.486a9 9 0 1 1-9.473-9.472c.405-.022.617.46.402.803a6.5 6.5 0 0 0 8.268 8.268c.344-.215.825-.003.803.401",
      chevron: "M9 5l7 7-7 7"
    }
    const key = name.startsWith("chevron") ? "chevron" : name
    const rotation = name === "chevron-down" ? 90 : name === "chevron-up" ? -90 : 0
    const path = paths[key] || ""
    return "data:image/svg+xml," + encodeURIComponent(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="' + path + '" fill="none" stroke="' + color + '" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"' + (rotation ? ' transform="rotate(' + rotation + ' 12 12)"' : "") + '/></svg>')
  }

  Connections {
    target: sddm
    function onLoginSucceeded() {
      root.authenticating = false
      root.signingOut = true
    }
    function onLoginFailed() {
      loginSubmitTimer.stop()
      root.authenticating = false
      root.signingOut = false
      password.text = ""
      errorMessage = "Incorrect password"
      showError = true
      password.forceActiveFocus()
    }
  }
  Component.onCompleted: {
    const rememberedUser = userCombo.find(selectedUser)
    if (rememberedUser >= 0) userCombo.currentIndex = rememberedUser
    if (userCombo.count > 0) selectedUser = userNameAt(userCombo.currentIndex)
    password.forceActiveFocus()
  }
}
