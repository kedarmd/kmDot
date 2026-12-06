import QtQuick
import Quickshell
import Quickshell.Io
import qs
import "../components"
import "../components/calendar.js" as Cal

PopupBase {
  id: root
  sockName: "kmdot-calendar"
  cardWidth: 424
  cardRadius: 20
  cardBorderWidth: 1
  cardBorderColor: Colors.outline_variant
  cardMinHeight: 704
  focusItem: nav

  // Positioning/focus/socket shell lives in PopupBase (anchorItem seam).
  property var events: null
  property var cells: []
  property date today: new Date()
  property date selectedDay: new Date()
  property int year: root.today.getFullYear()
  property int monthIndex: root.today.getMonth()
  property string syncText: ""
  property bool loading: false

  function buildCells() {
    root.cells = Cal.buildCells(root.year, root.monthIndex, root.today, root.selectedDay, root.events)
  }

  function shiftMonth(delta) {
    const next = Cal.shiftMonthState(root.year, root.monthIndex, delta)
    root.year = next.year
    root.monthIndex = next.monthIndex
    root.selectedDay = next.selectedDay
    root.buildCells()
  }

  function moveSelection(dx, dy) {
    const next = Cal.moveSelectionState(root.year, root.monthIndex, root.selectedDay, dx, dy)
    root.selectedDay = next.selectedDay
    root.year = next.year
    root.monthIndex = next.monthIndex
    root.buildCells()
  }

  function goToday() {
    root.today = new Date()
    root.year = root.today.getFullYear()
    root.monthIndex = root.today.getMonth()
    root.selectedDay = root.today
    root.buildCells()
  }

  function syncNow() {
    if (syncProc.running) return
    root.loading = true
    root.syncText = "Syncing\u2026"
    syncProc.exec(["sh", "-c", "$HOME/.config/kmdot/quickshell/scripts/calendar-sync.sh --force"])
  }

  function refreshNow() {
    if (syncProc.running) return
    root.loading = true
    root.syncText = "Syncing\u2026"
    syncProc.exec(["sh", "-c", "$HOME/.config/kmdot/quickshell/scripts/calendar-sync.sh"])
  }

  function parseEvents() {
    root.loading = false
    parseProc.exec(["sh", "-c", "$HOME/.config/kmdot/quickshell/scripts/calendar-events.mjs"])
  }

  function refreshItems() {
    root.buildCells()
    root.syncText = "Syncing\u2026"
    root.loading = true
    root.refreshNow()
  }

  function openedChange() {
    if (root.opened) nav.forceActiveFocus()
  }

  Component.onCompleted: {
    root.buildCells()
    root.syncNow()
  }

  // Periodic resync while logged in.
  Timer {
    interval: 1800000
    running: true
    repeat: true
    onTriggered: root.syncNow()
  }

  Process {
    id: syncProc
    stdout: SplitParser {
      splitMarker: "\n"
      onRead: function(data) {
        const line = String(data).trim()
        if (line) root.syncText = line
      }
    }
    onExited: {
      root.syncText = "Synced " + Cal.nowTime()
      root.parseEvents()
    }
  }

  Process {
    id: parseProc
    stdout: StdioCollector {
      onStreamFinished: {
        const parsed = Cal.parseEventsPayload(String(this.text))
        root.events = parsed.events
        if (!parsed.ok) root.syncText = "Calendar error"
        root.buildCells()
      }
    }
  }

  Item {
    id: nav
    width: parent.width
    height: 592
    focus: true
    Keys.onEscapePressed: root.close()
    Keys.onUpPressed: root.moveSelection(0, -7)
    Keys.onDownPressed: root.moveSelection(0, 7)
    Keys.onLeftPressed: root.moveSelection(-1, 0)
    Keys.onRightPressed: root.moveSelection(1, 0)
    Keys.onEnterPressed: root.close()
    Keys.onReturnPressed: root.close()
    Keys.onPressed: event => {
      if (event.key === Qt.Key_PageUp) { root.shiftMonth(-1); event.accepted = true }
      else if (event.key === Qt.Key_PageDown) { root.shiftMonth(1); event.accepted = true }
    }

    PopupHeader {
      title: Cal.monthTitle(root.year, root.monthIndex)
      icon: R1Icon { glyph: "\uf073"; font.pixelSize: Tokens.textTitle }
    }
    Label {
      y: 68; width: parent.width - 112
      text: Cal.selectedTitle(root.today)
      color: Tokens.on_surface_variant; elide: Text.ElideRight
    }
    Row {
      y: 60; anchors.right: parent.right; spacing: 24
      Repeater {
        model: [-1, 1]
        PillButton {
          required property var modelData
          buttonStyle: "pill"
          width: 40; height: 40; glyph: modelData < 0 ? "\uf053" : "\uf054"; glyphSize: 16
          onClicked: root.shiftMonth(modelData)
        }
      }
    }
    Row {
      y: 120; width: parent.width
      Repeater {
        model: ["S", "M", "T", "W", "T", "F", "S"]
        Label {
          role: "caption"
          required property var modelData
          width: parent.width / 7; height: 20; text: modelData
          horizontalAlignment: Text.AlignHCenter
        }
      }
    }
    Grid {
      y: 152; width: parent.width; columns: 7; rowSpacing: 4
      Repeater {
        model: root.cells
        Item {
          required property var modelData
          width: nav.width / 7; height: 40
          Rectangle {
            anchors.centerIn: parent; width: 40; height: 40; radius: 20
            color: modelData.isToday ? Colors.control : modelData.isSelected ? Tokens.primaryContainer : "transparent"
          }
          Label {
            anchors.centerIn: parent; text: modelData.date.getDate()
            color: modelData.isToday ? Colors.on_control : modelData.isSelected ? Tokens.on_primary_container : modelData.inMonth ? Tokens.on_surface : Tokens.on_surface_variant
            opacity: modelData.inMonth ? 1 : 0.6
            font.weight: modelData.isToday || modelData.isSelected ? Font.DemiBold : Font.Normal
          }
          Rectangle {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 4 }
            width: 3; height: 3; radius: 1.5; visible: modelData.hasEvents
            color: modelData.isToday ? Colors.on_control : Tokens.primary
          }
          MouseArea {
            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
            onClicked: {
              root.selectedDay = modelData.date
              root.year = modelData.date.getFullYear()
              root.monthIndex = modelData.date.getMonth()
              root.buildCells()
            }
          }
        }
      }
    }
    Rectangle { y: 432; width: parent.width; height: 1; color: Tokens.divider }
    Label {
      role: "section"
      y: 456; width: parent.width; text: Cal.selectedTitle(root.selectedDay).toUpperCase()
    }
    ScrollList {
      y: 492
      minHeight: 124
      maxHeight: 124
      spacing: 12

      Repeater {
        model: Cal.dayEvents(root.events, root.selectedDay)
        Item {
          required property var modelData
          required property int index
          width: parent.width; height: 56
          Rectangle { width: 4; height: parent.height; color: index % 2 === 0 ? Tokens.secondary : Tokens.tertiary }
          Label {
            role: "caption"
            x: 16; width: parent.width - 16; text: Cal.eventTime(modelData)
          }
          Item {
            id: titleClip
            x: 16; y: 24; width: parent.width - 16; height: 24; clip: true
            property bool marquee: false
            Label {
              id: shortTitle
              role: "subtitle"
              font.weight: Font.Normal
              width: parent.width; visible: !titleClip.marquee
              text: modelData.t; elide: Text.ElideRight
            }
            Label {
              id: longTitle
              role: "subtitle"
              font.weight: Font.Normal
              visible: titleClip.marquee; text: modelData.t
            }
            MouseArea {
              anchors.fill: parent; hoverEnabled: true
              onEntered: { if (!Tokens.reducedMotion && shortTitle.implicitWidth > titleClip.width) { titleClip.marquee = true; marquee.restart() } }
              onExited: { marquee.stop(); titleClip.marquee = false }
            }
            NumberAnimation {
              id: marquee; target: longTitle; property: "x"; from: titleClip.width; to: -longTitle.implicitWidth
              duration: Math.max(1000, longTitle.implicitWidth * 12)
            }
          }
        }
      }
      Label {
        visible: Cal.dayEvents(root.events, root.selectedDay).length === 0
        role: "caption"
        text: "No events"
      }
    }
  }
  bottomContent: Item {
    width: parent.width; height: 40
    Label {
      role: "caption"
      anchors.verticalCenter: parent.verticalCenter; width: parent.width - 136
      text: root.syncText; elide: Text.ElideRight
    }
    PillButton {
      anchors { right: parent.right; verticalCenter: parent.verticalCenter }
      width: 120; filled: true
      text: root.loading ? "Syncing…" : "Sync"; enabled: !root.loading
      onClicked: root.syncNow()
    }
  }
}
