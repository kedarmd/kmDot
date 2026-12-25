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

    // Single 12h charge chart inside a tonal well (replaces the redundant progress bar).
    Rectangle {
      id: graphWell
      width: parent.width
      height: 112
      radius: 12
      color: Colors.surface_alt
      visible: root.present && root.points.length >= 2

      readonly property color accentColor: root.charging ? Colors.success
        : root.percent <= 15 && !root.full ? Colors.error
        : Colors.primary
      onAccentColorChanged: graphCanvas.requestPaint()

      Canvas {
        id: graphCanvas
        anchors { fill: parent; leftMargin: 12; rightMargin: 12; topMargin: 12; bottomMargin: 26 }
        onPaint: {
          const ctx = getContext("2d")
          if (!ctx) return
          ctx.clearRect(0, 0, width, height)
          const pts = root.points
          if (pts.length < 2) return
          const area = { left: 2, top: 4, width: width - 4, height: height - 8 }

          // Subtle horizontal reference hairlines at 100%, 50%, and 0%.
          ctx.strokeStyle = Colors.outline_variant
          ctx.lineWidth = 1
          ctx.globalAlpha = 0.45
          for (const level of [0, 50, 100]) {
            const y = Math.round(BatteryLib.yForPct(level, area)) + 0.5
            ctx.beginPath()
            ctx.moveTo(area.left, y)
            ctx.lineTo(area.left + area.width, y)
            ctx.stroke()
          }
          ctx.globalAlpha = 1

          const strokeCol = graphWell.accentColor
          const bottomY = area.top + area.height
          const firstX = BatteryLib.xForEpoch(pts, pts[0].epoch, area)
          const lastPt = pts[pts.length - 1]
          const lastX = BatteryLib.xForEpoch(pts, lastPt.epoch, area)
          const lastY = BatteryLib.yForPct(lastPt.pct, area)

          // Soft vertical gradient area fill under the line.
          const grad = ctx.createLinearGradient(0, area.top, 0, bottomY)
          grad.addColorStop(0, Qt.rgba(strokeCol.r, strokeCol.g, strokeCol.b, 0.24))
          grad.addColorStop(1, Qt.rgba(strokeCol.r, strokeCol.g, strokeCol.b, 0.02))
          ctx.beginPath()
          ctx.moveTo(firstX, bottomY)
          for (let n = 0; n < pts.length; n++) {
            ctx.lineTo(BatteryLib.xForEpoch(pts, pts[n].epoch, area), BatteryLib.yForPct(pts[n].pct, area))
          }
          ctx.lineTo(lastX, bottomY)
          ctx.closePath()
          ctx.fillStyle = grad
          ctx.fill()

          // Crisp primary line.
          ctx.beginPath()
          ctx.lineJoin = "round"
          ctx.lineCap = "round"
          ctx.moveTo(firstX, BatteryLib.yForPct(pts[0].pct, area))
          for (let n = 1; n < pts.length; n++) {
            ctx.lineTo(BatteryLib.xForEpoch(pts, pts[n].epoch, area), BatteryLib.yForPct(pts[n].pct, area))
          }
          ctx.strokeStyle = strokeCol
          ctx.lineWidth = 2
          ctx.stroke()

          // Terminal dot.
          ctx.fillStyle = Colors.surface_alt
          ctx.beginPath()
          ctx.arc(lastX, lastY, 4.5, 0, Math.PI * 2)
          ctx.fill()
          ctx.fillStyle = strokeCol
          ctx.beginPath()
          ctx.arc(lastX, lastY, 2.75, 0, Math.PI * 2)
          ctx.fill()
        }
      }

      Item {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 12; rightMargin: 12; bottomMargin: 7 }
        height: timeLabelLeft.implicitHeight
        Label { id: timeLabelLeft; role: "hint"; text: "12h ago"; font.pixelSize: 11 }
        Label { anchors.right: parent.right; role: "hint"; text: "now"; font.pixelSize: 11 }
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
