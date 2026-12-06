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

  Item {
    width: parent.width; height: 352
    Row {
      spacing: 16
      R1Icon { glyph: "\uf0f3"; font.family: Tokens.fontGlyph; font.pixelSize: Tokens.textHeading; color: Colors.primary; anchors.verticalCenter: parent.verticalCenter }
      Label { text: "Messages"; font.pixelSize: Tokens.textHeading; font.weight: Font.DemiBold; }
    }
    Label {
      y: 64; width: parent.width
      text: root.notificationAppName || "Conversation"
      font.pixelSize: Tokens.textSubtitle; font.weight: Font.DemiBold; elide: Text.ElideRight
    }
    Label {
      y: 102; width: parent.width; height: 40
      text: root.messages.length + (root.messages.length === 1 ? " message" : " messages")
        + " · Most recent " + (root.messages.length ? root.messages[root.messages.length - 1].when : "now")
      font.pixelSize: Tokens.textCaption; color: Colors.text_alt; wrapMode: Text.WordWrap
    }
    Rectangle {
      y: 160; width: parent.width; height: 88; radius: 16; color: Colors.surface_alt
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
      y: 272; width: parent.width; height: 80; radius: 12; color: Colors.surface_alt
      TextEdit {
            selectionColor: Colors.text_selection
            selectedTextColor: Colors.on_text_selection
        cursorDelegate: Rectangle { width: 2; height: replyInput.cursorRectangle.height; color: Colors.cursor }
              id: replyInput
        anchors { fill: parent; margins: 16 }
        font.family: Tokens.fontUi; font.pixelSize: Tokens.textBody; color: Colors.text
        clip: true; wrapMode: TextEdit.Wrap; selectByMouse: true
        Label {
          anchors.fill: parent; visible: replyInput.text.length === 0
          text: root.liveNotification() && root.liveNotification().inlineReplyPlaceholder
            ? root.liveNotification().inlineReplyPlaceholder : "Write a reply…"
          font: replyInput.font; color: Tokens.mutedText; wrapMode: Text.WordWrap
        }
        Keys.onReturnPressed: event => {
          if (event.modifiers & Qt.ControlModifier) root.sendReply()
          else replyInput.insert(replyInput.cursorPosition, "\n")
          event.accepted = true
        }
      }
    }
  }
  bottomContent: Row {
    width: parent.width; height: 34; spacing: 8
    PillButton {
      buttonStyle: "action"
      width: (parent.width - 8) / 2; anchors.top: parent.top; anchors.bottom: parent.bottom
      text: "Cancel"; textSize: 13
      filled: true; inactiveFillColor: Colors.surface_alt
      onClicked: root.close()
    }
    PillButton {
      buttonStyle: "action"
      width: (parent.width - 8) / 2; anchors.top: parent.top; anchors.bottom: parent.bottom
      text: "Send reply"; textSize: 13
      active: true; fillColor: Colors.button; activeTextColor: Colors.on_button
      enabled: replyInput.text.trim().length > 0 && !!root.liveNotification()
        && root.liveNotification().hasInlineReply
      onClicked: root.sendReply()
    }
  }
}
