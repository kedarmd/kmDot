import QtQuick
import Quickshell
import qs
import "../components"

PopupBase {
  id: root
  sockName: "kmdot-notification-reply"
  animatePresentation: !Tokens.reducedMotion
  title: "Messages"
  cardWidth: 424
  cardMinHeight: 456
  cardMaxHeight: Math.min(488, root.height - 80)
  cardRadius: 20
  cardBorderWidth: 1
  cardBorderColor: Colors.outline_variant
  socketEnabled: false
  property var notificationId: null
  property string notificationAppName: ""
  property var messages: []
  focusItem: replyInput

  function liveNotification() {
    return root.scope && root.scope.notificationById && root.notificationId !== null
      ? root.scope.notificationById(root.notificationId) : null
  }

  function present(notif, thread) {
    if (!notif || !notif.hasInlineReply) return
    root.notificationId = notif.id
    root.notificationAppName = String(notif.appName || "")
    root.messages = thread || []
    replyInput.text = ""
    root.open()
    messageList.positionViewAtEnd()
  }

  function sendReply() {
    const value = replyInput.text.trim()
    const notif = root.liveNotification()
    if (!value || !notif || !notif.hasInlineReply) return
    notif.sendInlineReply(value)
    root.close()
  }

  Connections {
    target: root.liveNotification()
    function onClosed() { root.close() }
  }

  PopupHeader {
    title: "Messages"
    role: "heading"
    icon: R1Icon { glyph: "\uf0f3"; font.pixelSize: Tokens.textHeading; color: Tokens.primary }
  }

  Column {
    width: parent.width
    spacing: 8
    Label {
      role: "subtitle"
      width: parent.width
      text: root.notificationAppName || "Conversation"
      elide: Text.ElideRight
    }
    Label {
      role: "caption"
      width: parent.width
      text: root.messages.length + (root.messages.length === 1 ? " message" : " messages")
        + " · Most recent " + (root.messages.length ? root.messages[root.messages.length - 1].when : "now")
      wrapMode: Text.WordWrap
    }
  }

  Rectangle {
    width: parent.width; height: 88; radius: 16; color: Tokens.surfaceContainer
    ListView {
      id: messageList
      anchors { fill: parent; margins: 16 }
      clip: true; spacing: 12; model: root.messages
      delegate: Label {
        required property var modelData
        width: messageList.width; text: modelData.text
        wrapMode: Text.Wrap
      }
    }
  }

  Rectangle {
    width: parent.width; height: 80; radius: 12; color: Tokens.surfaceContainer
    TextEdit {
      id: replyInput
      anchors { fill: parent; margins: 16 }
      selectionColor: Colors.text_selection
      selectedTextColor: Colors.on_text_selection
      cursorDelegate: Rectangle { width: 2; height: replyInput.cursorRectangle.height; color: Colors.cursor }
      font.family: Tokens.fontUi; font.pixelSize: Tokens.textBody; color: Tokens.on_surface
      clip: true; wrapMode: TextEdit.Wrap; selectByMouse: true
      Label {
        anchors.fill: parent; visible: replyInput.text.length === 0
        text: root.liveNotification() && root.liveNotification().inlineReplyPlaceholder
          ? root.liveNotification().inlineReplyPlaceholder : "Write a reply…"
        role: "hint"; wrapMode: Text.WordWrap
      }
      Keys.onReturnPressed: event => {
        if (event.modifiers & Qt.ControlModifier) root.sendReply()
        else replyInput.insert(replyInput.cursorPosition, "\n")
        event.accepted = true
      }
    }
  }

  bottomContent: Row {
    width: parent.width; spacing: 8
    PillButton {
      width: (parent.width - 8) / 2
      text: "Cancel"; textSize: 13; filled: true
      onClicked: root.close()
    }
    PillButton {
      width: (parent.width - 8) / 2
      text: "Send reply"; textSize: 13; active: true
      enabled: replyInput.text.trim().length > 0 && !!root.liveNotification()
        && root.liveNotification().hasInlineReply
      onClicked: root.sendReply()
    }
  }
}
