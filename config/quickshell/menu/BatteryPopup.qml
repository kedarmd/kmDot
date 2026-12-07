import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs
import "../components"
import "../components/nerdicons.js" as NerdIcons
import "../components/battery.js" as BatteryLib
import "../components/format.js" as Format

PopupBase {
  id: root
  sockName: "kmdot-battery"
  cardWidth: 424
  cardRadius: 20
  cardBorderWidth: 1
  cardBorderColor: Colors.outline_variant
  cardMinHeight: 0

  // anchorItem seam: set by the bar module before toggling (see PopupBase).
  property var points: []
  property var _raw: []

  readonly property var battery: UPower.displayDevice
  readonly property bool present: battery ? battery.isPresent : false
  readonly property int percent: root.present ? BatteryLib.percentOf(battery.percentage) : 0
  readonly property bool charging: root.present && battery.state === UPowerDeviceState.Charging
  readonly property bool discharging: root.present && battery.state === UPowerDeviceState.Discharging
  readonly property bool full: root.present && battery.state === UPowerDeviceState.FullyCharged
  readonly property real rate: root.present ? battery.changeRate : 0

  function batteryGlyph() {
    return NerdIcons.glyph(BatteryLib.iconName(root.percent))
  }

  function buildHistory() {
    root.points = BatteryLib.downsample(BatteryLib.parseHistory(root._raw), 90)
    root._raw = []
    graphCanvas.requestPaint()
  }

  function loadHistory() {
    root._raw = []
    histProc.exec(["sh", "-c", "$HOME/.config/kmdot/quickshell/scripts/battery-history.sh"])
  }

  function refreshItems() { root.loadHistory() }

  Timer {
    interval: 30000
    repeat: true
    running: root.opened
    onTriggered: root.loadHistory()
  }

  Process {
    id: histProc
    stdout: SplitParser {
      splitMarker: "\n"
      onRead: function(data) {
        const line = String(data).trim()
        if (line) root._raw.push(line)
      }
    }
    onExited: root.buildHistory()
  }

  Column {
    width: parent.width
    spacing: 16

    PopupHeader {
      title: "Battery"
      icon: R1Icon { glyph: root.batteryGlyph(); font.pixelSize: Tokens.textTitle; color: Colors.primary }
    }

    Column {
      width: parent.width
      spacing: 4
      Row {
        spacing: 8
        Label {
          id: percentValue
          text: root.present ? root.percent.toString() : "—"
          font.pixelSize: Tokens.textDisplay; font.weight: Font.DemiBold
          color: root.charging ? Colors.success : Colors.text
        }
        Label {
          text: "%"; visible: root.present
          anchors.baseline: percentValue.baseline
          role: "title"
          color: root.charging ? Colors.success : Colors.text_alt
        }
      }
      Label {
        width: parent.width
        role: "subtitle"
        font.weight: root.charging ? Font.DemiBold : Font.Normal
        text: !root.present ? "No battery detected" : root.charging ? "Charging" : (root.full ? "Fully charged" : "Until your next recharge")
      }
      Label {
        role: "caption"
        width: parent.width
        visible: root.present && !root.full
        text: "About " + (Format.formatDuration(root.charging ? battery.timeToFull : battery.timeToEmpty) || "—")
          + (root.charging ? " until full · Charging at " : " remaining · Using ") + root.rate.toFixed(1) + " W"
      }
    }

    Rectangle {
      width: parent.width
      visible: root.present && !root.charging
      radius: 16
      color: Colors.surface_alt
      implicitHeight: chartColumn.implicitHeight + 32
      Column {
        id: chartColumn
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 }
        spacing: 8
        Label { role: "section"; text: "LAST 12 HOURS" }
        Item {
          width: parent.width
          height: 102
          Label {
            role: "caption"
            anchors.centerIn: parent
            visible: root.points.length < 2
            text: "No charge history yet"
          }
          Row {
            anchors.fill: parent
            spacing: 6
            Column {
              width: 24
              height: parent.height - 8
              spacing: 14
              Label { role: "caption"; text: "100" }
              Label { role: "caption"; text: "50" }
              Label { role: "caption"; text: "0" }
            }
            Canvas {
              id: graphCanvas
              width: parent.width - 30
              height: parent.height
              onPaint: {
                const ctx = getContext("2d")
                if (!ctx) return
                ctx.clearRect(0, 0, width, height)
                const pts = root.points
                const area = BatteryLib.plotArea(width, height)
                ctx.lineWidth = 1
                ctx.strokeStyle = Colors.outline_variant
                for (const val of [0, 50, 100]) {
                  const y = BatteryLib.yForPct(val, area)
                  ctx.beginPath(); ctx.moveTo(area.left, y); ctx.lineTo(area.left + area.width, y); ctx.stroke()
                }
                if (pts.length < 2) return
                ctx.beginPath()
                ctx.moveTo(BatteryLib.xForEpoch(pts, pts[0].epoch, area), BatteryLib.yForPct(pts[0].pct, area))
                for (let n = 1; n < pts.length; n++) {
                  ctx.lineTo(BatteryLib.xForEpoch(pts, pts[n].epoch, area), BatteryLib.yForPct(pts[n].pct, area))
                }
                ctx.strokeStyle = Colors.primary; ctx.lineWidth = 2; ctx.stroke()
                const last = pts[pts.length - 1]
                const lx = BatteryLib.xForEpoch(pts, last.epoch, area)
                const ly = BatteryLib.yForPct(last.pct, area)
                ctx.fillStyle = Colors.primary; ctx.beginPath(); ctx.arc(lx, ly, 2, 0, Math.PI * 2); ctx.fill()
                ctx.font = Tokens.textCaption + 'px "' + Tokens.fontUi + '"'; ctx.fillStyle = Colors.primary
                ctx.fillText(Math.round(last.pct) + "%", Math.max(2, Math.min(width - 30, lx - 18)), Math.min(height - 1, ly + 18))
              }
            }
          }
        }
        Item {
          width: parent.width; height: nowText.implicitHeight
          Label { role: "caption"; text: root.points.length > 0 ? Format.formatHourMinute(root.points[0].epoch) : "" }
          Label { id: nowText; anchors.right: parent.right; role: "caption"; text: "Now" }
        }
      }
    }

    Label { role: "section"; text: "POWER PROFILE" }
    Row {
      width: parent.width
      spacing: 8
      Repeater {
        model: [
          { label: "Saver", value: PowerProfile.PowerSaver, enabled: true },
          { label: "Balanced", value: PowerProfile.Balanced, enabled: true },
          { label: "Performance", value: PowerProfile.Performance, enabled: PowerProfiles.hasPerformanceProfile }
        ]
        delegate: PillButton {
          required property var modelData
          buttonStyle: "pill"
          width: (parent.width - 16) / 3
          filled: true
          active: PowerProfiles.profile === modelData.value
          enabled: modelData.enabled
          text: modelData.label
          onClicked: PowerProfiles.profile = modelData.value
        }
      }
    }
    Label {
      role: "caption"
      width: parent.width
      text: !PowerProfiles.hasPerformanceProfile ? "Performance is unavailable on this device."
        : PowerProfiles.profile === PowerProfile.PowerSaver ? "Lower power use for longer battery life."
        : PowerProfiles.profile === PowerProfile.Performance ? "More power for demanding tasks."
        : "Balanced power for everyday work."
    }
  }
}
