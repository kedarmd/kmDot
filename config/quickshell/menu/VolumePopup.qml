import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs
import "../components"

PopupBase {
  id: root
  sockName: "kmdot-volume"
  cardWidth: 424
  cardRadius: 20
  cardBorderWidth: 1
  cardBorderColor: Colors.outline_variant

  // anchorItem seam: set by the bar module before toggling (see PopupBase).
  property var sinks: []
  property var sources: []
  property bool sinkListRecovering: false
  property bool sourceListRecovering: false

  readonly property var source: Pipewire.defaultAudioSource
  readonly property var availableBluetoothAudioDevices: BluetoothStore.devices.filter(d =>
    d.paired && !d.connected && d.icon === "\uf025")

  // Keeps every listed node bound (untracked PwNode stays at ready=false / volume 0).
  PwObjectTracker {
    objects: root.sinks.concat(root.sources)
  }

  // Two device sections share one card. Extra hardware devices scroll inside
  // their short lists so the primary controls stay visible.
  readonly property int listMaxHeight: 176

  // Classify capture nodes off base PwNodeType bits (Audio=1 Video=2 Stream=4 Source=8 Sink=16)
  // so app streams, V4L2 camera, and loopback monitor sources are excluded.
  function isMicNode(n) {
    if (!n) return false
    const t = n.type
    return (t & PwNodeType.Source) === PwNodeType.Source
      && (t & PwNodeType.Audio) === PwNodeType.Audio
      && (t & PwNodeType.Stream) !== PwNodeType.Stream
      && (t & PwNodeType.Video) !== PwNodeType.Video
  }

  // Compare by node id so the 3s rebuild doesn't reset PwObjectTracker bindings.
  function sameIds(a, b) {
    if (a.length !== b.length) return false
    for (let i = 0; i < a.length; i++) {
      if (!a[i] || !b[i] || a[i].id !== b[i].id) return false
    }
    return true
  }

  function isInternalNode(n) {
    if (!n) return false
    const props = n.properties || {}
    if (props["device.form-factor"] === "internal") return true
    const nm = String(n.name || "")
    return nm.indexOf("alsa_") === 0 && nm.indexOf("pci") >= 0
  }

  function sortDevices(arr) {
    arr.sort((a, b) => {
      const aIn = root.isInternalNode(a) ? 0 : 1
      const bIn = root.isInternalNode(b) ? 0 : 1
      if (aIn !== bIn) return aIn - bIn
      return (a.description || "").localeCompare(b.description || "")
    })
  }

  function rebuildSinks() {
    const all = Pipewire.nodes.values ? Pipewire.nodes.values : []
    const arr = all.filter(n => n && n.isSink && !n.isStream)
    root.sortDevices(arr)
    if (arr.length === 0 && root.sinks.length > 0) {
      root.sinkListRecovering = true
      sinkEmptyGrace.restart()
      return
    }
    sinkEmptyGrace.stop()
    root.sinkListRecovering = false
    if (!root.sameIds(arr, root.sinks)) root.sinks = arr
  }

  function rebuildSources() {
    const all = Pipewire.nodes.values ? Pipewire.nodes.values : []
    const arr = all.filter(n => root.isMicNode(n))
    root.sortDevices(arr)
    if (arr.length === 0 && root.sources.length > 0) {
      root.sourceListRecovering = true
      sourceEmptyGrace.restart()
      return
    }
    sourceEmptyGrace.stop()
    root.sourceListRecovering = false
    if (!root.sameIds(arr, root.sources)) root.sources = arr
  }

  Timer { id: sinkEmptyGrace; interval: 2500; onTriggered: { root.sinks = []; root.sinkListRecovering = false } }
  Timer { id: sourceEmptyGrace; interval: 2500; onTriggered: { root.sources = []; root.sourceListRecovering = false } }

  function refreshItems() {
    root.rebuildSinks()
    root.rebuildSources()
    BluetoothStore.refresh()
  }

  property real micLevel: 0
  property string meterTarget: ""

  function meterScript() { return Quickshell.env("HOME") + "/.config/kmdot/quickshell/scripts/mic-level.mjs" }

  function startMeter() {
    const src = Pipewire.defaultAudioSource
    const name = src ? String(src.name || "") : ""
    if (name === "") { root.stopMeter(); return }
    if (meterProc.running && root.meterTarget === name) return
    root.stopMeter()
    root.meterTarget = name
    meterProc.exec(["node", root.meterScript(), name])
  }

  function stopMeter() {
    meterProc.running = false
    root.meterTarget = ""
    root.micLevel = 0
  }

  function openedChange() {
    if (root.opened) {
      root.startMeter()
      BluetoothStore.refresh()
      if (BluetoothStore.enabled) BluetoothStore.startDiscovery()
    } else {
      root.stopMeter()
      BluetoothStore.stopDiscovery()
    }
  }
  onSourceChanged: if (root.opened) root.startMeter()

  Process {
    id: meterProc
    stdout: SplitParser {
      splitMarker: "\n"
      onRead: function(data) {
        const v = parseFloat(String(data).trim())
        if (!Number.isNaN(v)) root.micLevel = Math.max(0, Math.min(1, v))
      }
    }
    onExited: root.micLevel = 0
  }

  Timer {
    interval: 3000
    repeat: true
    running: root.opened
    onTriggered: { root.rebuildSinks(); root.rebuildSources(); BluetoothStore.refresh(); root.startMeter() }
  }

  Column {
    width: parent.width
    spacing: 16

    PopupHeader {
      title: "Sound"
      icon: R1Icon { glyph: "\uf028"; font.pixelSize: Tokens.textTitle; color: Colors.primary }
    }

    Rectangle {
      visible: nowPlaying.player !== null
      width: parent.width
      height: 176
      radius: 16
      color: Colors.surface_alt
      NowPlaying { id: nowPlaying; active: root.opened; anchors { left: parent.left; right: parent.right; top: parent.top; margins: 16 } }
    }

    Label { role: "section"; text: "OUTPUT DEVICES" }

    ScrollList {
      maxHeight: root.listMaxHeight
      minHeight: 24
      spacing: 16
      Label {
        visible: root.sinks.length === 0
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        role: "hint"
        text: root.sinkListRecovering ? "Switching output device…" : "No output devices"
      }
      Repeater {
        model: root.sinks
        delegate: AudioDeviceControl { isInput: false }
      }
    }

    Repeater {
      model: root.availableBluetoothAudioDevices
      delegate: Item {
        required property var modelData
        width: parent.width
        height: 24
        Label { anchors.left: parent.left; width: parent.width - 80; role: "subtitle"; text: modelData.name; elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter }
        Label { anchors.right: parent.right; width: 80; role: "caption"; text: "Connect"; horizontalAlignment: Text.AlignRight; verticalAlignment: Text.AlignVCenter }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: BluetoothStore.activate(modelData) }
      }
    }

    Rectangle { width: parent.width; height: 1; color: Tokens.divider }

    Item {
      width: parent.width
      height: inputLabel.implicitHeight
      Label { id: inputLabel; role: "section"; text: "INPUT DEVICES" }
      Rectangle {
        width: 152; height: 4; radius: 2
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        color: Tokens.outlineVariant
        Rectangle {
          width: parent.width * root.micLevel; height: parent.height; radius: parent.radius; color: Colors.success
          Behavior on width { NumberAnimation { duration: Tokens.meterMotion; easing.type: Easing.Linear } }
        }
      }
    }

    ScrollList {
      maxHeight: root.listMaxHeight
      minHeight: 24
      spacing: 16
      Label {
        visible: root.sources.length === 0
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        role: "hint"
        text: root.sourceListRecovering ? "Switching input device…" : "No input devices"
      }
      Repeater {
        model: root.sources
        delegate: AudioDeviceControl { isInput: true }
      }
    }

    Repeater {
      model: root.availableBluetoothAudioDevices
      delegate: ListCard {
        required property var modelData
        title: modelData.name + " microphone"
        subtitle: "Not connected"
        glyph: "\uf130"
        trailing: R1Icon { glyph: "\uf105"; color: Colors.text_alt; anchors.verticalCenter: parent.verticalCenter }
        onClicked: BluetoothStore.activate(modelData)
      }
    }
  }
}
