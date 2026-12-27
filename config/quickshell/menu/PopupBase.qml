import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs
import "../components"
import "../components/popuppos.js" as Pos

PanelWindow {
  id: root

  property BarPopupHost barHost: null
  readonly property real availableHeight: barHost ? barHost.height : height
  readonly property real pageHeight: Math.max(0, Math.min(availableHeight - 80,
    cardMaxHeight > 0 ? cardMaxHeight : Infinity, Math.max(cardMinHeight,
      body.implicitHeight + footerSlot.height + (footerSlot.children.length ? 16 : 0) + cardChrome)))

  visible: !root.barHost && root.presentationVisible
  color: Qt.rgba(0, 0, 0, 0)
  focusable: true

  // NOTE: Pos.primaryScreen (indexed), not .values — the .values snapshot does
  // not track the model (reads empty while screens is populated), which
  // unmapped overlays while opened stayed true. Same reason for the indexed
  // loop in posProc.
  screen: Pos.primaryScreen(Quickshell.screens)

  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
  WlrLayershell.exclusionMode: ExclusionMode.Ignore

  anchors { top: true; bottom: true; left: true; right: true }

  property bool animatePresentation: true
  property bool opened: false
  readonly property bool presentationVisible: presentation.presented
  property SurfacePresentation presentation: SurfacePresentation { opened: root.opened }
  onOpenedChanged: root.openedChange()
  property var scope: null
  // anchorItem seam: the bar module sets this to itself right before toggling
  // so the card opens on that module's screen (see applyAnchor). anchorX is
  // local to that screen; sub-popups may inherit it before opening.
  property var anchorItem: null
  property real anchorX: -1
  property bool anchorGlobal: false
  property string sockName: "kmdot-connection"
  property bool socketEnabled: true
  property string title: "Connections"
  property real cardWidth: 424
  // Opt-in chrome lets individual popups migrate without restyling siblings.
  property real cardRadius: 20
  property real cardBorderWidth: 1
  property color cardBorderColor: Colors.outline_variant
  property bool closeButtonVisible: true
  property bool dimBackground: false
  property bool centerCard: false

  // Ordinary dropdowns leave the bar interactive. Its controls toggle their
  // own panel and close siblings through the existing surface coordinator.
  // Modal/centered surfaces retain their full-screen input capture.
  mask: Region {
    x: 0
    y: root.centerCard || root.dimBackground ? 0 : Tokens.barHeight
    width: root.width
    height: Math.max(0, root.height - y)
  }
  // Card vertical chrome (top+bottom padding) and optional height cap (0 = uncapped).
  // Taller panel cards set explicit bounds to match their Penpot frames.
  property real cardChrome: 48
  property real cardMinHeight: 0
  property real cardMaxHeight: 0
  property alias bottomContent: footerSlot.data
  property bool escapeCloses: true
  property bool tabNavigation: false
  // Focus seam: the item that should hold keyboard focus while open.
  // Subclasses with their own focus owner override it (Calendar's nav Column,
  // WifiAdd's ssidInput); the focus timer below yields to it. Defaults to the
  // base content Item (Escape/backdrop handling).
  property Item focusItem: content
  default property alias content: body.data
  function navigateTab(direction) {}

  readonly property string sockPath: {
    const rt = Quickshell.env("XDG_RUNTIME_DIR")
    return (rt ? rt : "/tmp") + "/" + root.sockName + ".sock"
  }

  function pickScreen() { posProc.exec(["sh", "-c", "hyprctl cursorpos"]) }

  function applyAnchor() {
    if (root.anchorItem) {
      root.anchorX = -1
      root.anchorGlobal = false
      const anchor = Pos.anchorForItem(root.anchorItem, Quickshell.screens,
        root.anchorItem.QsWindow.window)
      root.anchorItem = null
      if (anchor) {
        if (anchor.screen) root.screen = anchor.screen
        root.anchorX = anchor.centerX
        root.anchorGlobal = !!anchor.global
      }
    }
    if (root.anchorX < 0 || !root.screen) root.pickScreen()
  }

  Component.onCompleted: {
    if (root.scope && root.scope.registerSurface) root.scope.registerSurface(root)
  }

  function open() {
    root.applyAnchor()
    if (root.barHost) root.barHost.present(root)
    if (root.scope && root.scope.closeAllExcept) root.scope.closeAllExcept(root)
    root.opened = true
    focusTimer.start()
    root.refreshItems()
  }

  function close() { root.opened = false }
  function toggle() { if (root.opened) root.close(); else root.open() }
  function refreshItems() {}
  function openedChange() {}

  // Hand off to a sub-popup: it appears at this popup's anchor/screen and
  // returns here (via its returnPopup) on back/success.
  function openChild(popup) {
    if (!popup) return
    root.close()
    root.inheritAnchor(popup)
    popup.returnPopup = root
    popup.open()
  }

  function inheritAnchor(popup) {
    if (!popup) return
    popup.screen = root.screen
    popup.anchorX = root.anchorX
    popup.anchorGlobal = root.anchorGlobal
  }

  SocketServer {
    active: root.socketEnabled
    path: root.sockPath
    handler: Socket {
      onConnectedChanged: if (connected) root.toggle()
    }
  }

  Timer {
    id: focusTimer
    interval: 60
    repeat: true
    onTriggered: {
      if (!root.opened) { focusTimer.stop(); return }
      // Yield to whichever item holds window focus (e.g. a subclass focusItem):
      // only grab when nothing does. Checking content.activeFocus alone is not
      // enough — a focused plain-Item child does not propagate activeFocus up,
      // so the old guard stole focus back every tick (broke Calendar nav).
      const win = content.Window.window
      const holder = win ? win.activeFocusItem : null
      if (holder === root.focusItem) { focusTimer.stop(); return }
      // Anything else (nothing focused yet, or a lost race that left focus on
      // content): steer back to the declared focus owner and keep polling
      // until it holds.
      root.focusItem.forceActiveFocus()
    }
  }

  Process {
    id: posProc
    stdout: StdioCollector {
      onStreamFinished: {
        const m = /(-?\d+),\s*(-?\d+)/.exec(String(this.text).trim())
        if (!m) return
        const x = parseInt(m[1], 10)
        const y = parseInt(m[2], 10)
        for (let i = 0; i < Quickshell.screens.length; i++) {
          const s = Quickshell.screens[i]
          if (x >= s.x && x < s.x + s.width && y >= s.y && y < s.y + s.height) {
            root.screen = s
            return
          }
        }
      }
    }
  }

  function slide(direction, entering) {
    slideAnimation.stop()
    if (entering) offset.x = direction * 42
    if (!direction) return
    slideAnimation.to = entering ? 0 : direction * 42
    slideAnimation.restart()
  }

  // Keep the visual tree attached to its final window throughout its lifetime.
  property Item pageBody: FocusScope {
    id: content
    parent: root.barHost ? root.barHost.viewport : root.contentItem
    anchors.fill: parent
    visible: !root.barHost || root.presentationVisible
    enabled: !root.barHost || root.opened
    focus: root.opened
    transform: Translate { id: offset }
    NumberAnimation {
      id: slideAnimation
      target: offset; property: "x"
      duration: Tokens.motionEmphasized
      easing.type: Tokens.motionEasing
    }
    Keys.onEscapePressed: if (root.escapeCloses) root.close()
    Keys.onTabPressed: function(event) {
      if (!root.tabNavigation) return
      root.navigateTab(1)
      event.accepted = true
    }
    Keys.onBacktabPressed: function(event) {
      if (!root.tabNavigation) return
      root.navigateTab(-1)
      event.accepted = true
    }

    Rectangle {
      anchors.fill: parent
      color: Colors.scrim
      opacity: root.dimBackground && root.opened ? 0.3 : 0
      Behavior on opacity {
        NumberAnimation { duration: root.animatePresentation ? Tokens.motionStandard : 0; easing.type: Tokens.motionEasing }
      }
    }

    MouseArea {
      anchors.fill: parent
      enabled: !root.barHost
      onClicked: root.close()
    }

    Rectangle {
      id: card
      objectName: "popupCard"
      width: root.cardWidth
      height: root.pageHeight
      radius: root.cardRadius
      color: root.barHost ? "transparent" : Colors.surface
      border.width: root.barHost ? 0 : root.cardBorderWidth
      border.color: root.cardBorderColor
      opacity: root.opened ? 1 : 0

      // Resolve geometry immediately: animating height makes newly mapped
      // panels unroll from the top while their opacity is still fading in.
      Behavior on opacity {
        NumberAnimation { duration: root.animatePresentation ? Tokens.motionStandard : 0; easing.type: Tokens.motionEasing }
      }
      y: root.barHost ? 0 : root.centerCard ? (parent.height - card.height) / 2 : Tokens.barHeight + Tokens.barGap
      x: root.barHost ? (parent.width - width) / 2 : root.centerCard
        ? (parent.width - card.width) / 2
        : root.anchorX >= 0
        ? Pos.cardXFor(root.anchorX, card.width, root.screen, root.anchorGlobal)
        : parent.width - card.width - 16

      MouseArea { anchors.fill: parent }

      Flickable {
        id: bodyViewport
        anchors {
          top: parent.top
          left: parent.left
          right: parent.right
          bottom: footerSlot.children.length > 0 ? footerSlot.top : parent.bottom
          leftMargin: 24
          rightMargin: 24
          topMargin: 24
          bottomMargin: footerSlot.children.length > 0 ? 16 : 24
        }
        clip: true
        contentWidth: width
        contentHeight: body.implicitHeight
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        Column {
          id: body
          width: bodyViewport.width
          spacing: 16
        }
      }

      Item {
        id: footerSlot
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 24; rightMargin: 24; bottomMargin: 24 }
        height: children.length > 0 ? childrenRect.height : 0
      }

      R1Icon {
        visible: root.closeButtonVisible
        width: 24
        height: 24
        anchors { top: parent.top; right: parent.right; topMargin: 24; rightMargin: 24 }
        glyph: "\uf00d"
        font.family: Tokens.fontGlyph
        font.pixelSize: Tokens.textSubtitle
        color: Colors.text_alt
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        MouseArea {
          anchors.fill: parent
          anchors.margins: -8
          cursorShape: Qt.PointingHandCursor
          onClicked: root.close()
        }
      }
    }
  }
}
