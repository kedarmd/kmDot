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
      icon: R1Icon { glyph: root.batteryGlyph(); font.pixelSize: Tokens.textTitle; color: root.charging ? Colors.success : Colors.primary }
    }

    // Dominant figure left, compact metadata right.
    Item {
      width: parent.width
      height: percentRow.implicitHeight
      Row {
        id: percentRow
        spacing: 6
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
      Column {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Label {
          anchors.right: parent.right
          visible: !root.present || root.charging || root.full
          role: "subtitle"
          color: root.charging ? Colors.success : Colors.text
          text: !root.present ? "No battery" : root.charging ? "Charging" : "Full"
        }
        Label {
          anchors.right: parent.right
          visible: root.present && !root.full
          role: "caption"
          text: (Format.formatDuration(root.charging ? battery.timeToFull : battery.timeToEmpty) || "—") + " · " + root.rate.toFixed(1) + " W"
        }
      }
    }

    Rectangle {
      width: parent.width
      height: 4
      radius: 2
      visible: root.present
      color: Colors.surface_high
      Rectangle {
        width: parent.width * root.percent / 100
        height: parent.height
        radius: parent.radius
        color: root.charging ? Colors.success : root.percent <= 15 && !root.full ? Colors.error : Colors.primary
      }
    }

    // Compact 12h sparkline: no label, axes or caption.
    Canvas {
      id: graphCanvas
      width: parent.width
      height: 32
      visible: root.present && !root.charging && root.points.length >= 2
      onPaint: {
        const ctx = getContext("2d")
        if (!ctx) return
        ctx.clearRect(0, 0, width, height)
        const pts = root.points
        if (pts.length < 2) return
        const area = { left: 2, top: 3, width: width - 4, height: height - 6 }
        ctx.beginPath()
        ctx.moveTo(BatteryLib.xForEpoch(pts, pts[0].epoch, area), BatteryLib.yForPct(pts[0].pct, area))
        for (let n = 1; n < pts.length; n++) {
          ctx.lineTo(BatteryLib.xForEpoch(pts, pts[n].epoch, area), BatteryLib.yForPct(pts[n].pct, area))
        }
        ctx.strokeStyle = Colors.primary; ctx.lineWidth = 1.5; ctx.stroke()
        const last = pts[pts.length - 1]
        ctx.fillStyle = Colors.primary; ctx.beginPath()
        ctx.arc(BatteryLib.xForEpoch(pts, last.epoch, area), BatteryLib.yForPct(last.pct, area), 2, 0, Math.PI * 2); ctx.fill()
      }
    }

    // Slim 3-segment power profile control.
    Rectangle {
      width: parent.width
      height: 32
      radius: 8
      color: Colors.surface_alt
      Row {
        anchors.fill: parent
        anchors.margins: 2
        spacing: 2
        Repeater {
          model: [
            { label: "Saver", value: PowerProfile.PowerSaver, enabled: true },
            { label: "Balanced", value: PowerProfile.Balanced, enabled: true },
            { label: "Performance", value: PowerProfile.Performance, enabled: PowerProfiles.hasPerformanceProfile }
          ]
          delegate: PillButton {
            required property var modelData
            width: (parent.width - 4) / 3
            height: parent.height
            implicitHeight: 28
            radius: 6
            filled: true
            inactiveFillColor: Colors.surface_alt
            textSize: Tokens.textCaption
            active: PowerProfiles.profile === modelData.value
            enabled: modelData.enabled
            text: modelData.label
            onClicked: PowerProfiles.profile = modelData.value
          }
        }
      }
    }
  }
}
