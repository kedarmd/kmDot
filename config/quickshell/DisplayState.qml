pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "components/displaystate.js" as DS

// Owns monitor discovery, display changes, persistence, and backlight state.
// UI code submits one intent at a time; Hyprland's actual monitor inventory is
// read back after each completed change and remains the source of truth.
Singleton {
  id: root

  property var displays: []
  property int selectedIdx: 0
  property string currentMode: "extend"
  property bool monitorsActive: false
  property bool changeBusy: false
  property string changeError: ""
  property var extendPositions: ({})

  readonly property var selectedDisplay: selectedIdx >= 0 && selectedIdx < displays.length
    ? displays[selectedIdx] : null
  readonly property string selectedName: selectedDisplay ? selectedDisplay.name : ""

  // Backlight cache is keyed by connector, then brightnessctl device.
  property var backlightMap: ({})
  property var deviceLevels: ({})
  property string _setDevice: ""
  property var _pendingSets: ({})
  property int _pollIdx: 0
  property string _gettingDevice: ""
  property var _maxQueue: []
  property string _maxDevice: ""

  readonly property bool selectedHasBacklight: selectedName in backlightMap
  readonly property string selectedDevice: selectedHasBacklight ? backlightMap[selectedName] : ""
  readonly property real selectedScale: selectedDisplay ? selectedDisplay.scale : 1
  readonly property string barDevice: {
    for (let i = 0; i < displays.length; i++)
      if (displays[i].focused && displays[i].name in backlightMap) return backlightMap[displays[i].name]
    for (let i = 0; i < displays.length; i++)
      if (displays[i].name in backlightMap) return backlightMap[displays[i].name]
    for (const connector in backlightMap) return backlightMap[connector]
    return ""
  }
  readonly property bool barHasBacklight: barDevice !== ""
  readonly property int barPercent: percentFor(barDevice)

  function curFor(device) {
    return device && device in deviceLevels ? deviceLevels[device].cur : 0
  }
  function maxFor(device) {
    return device && device in deviceLevels ? deviceLevels[device].max : 1
  }
  function percentFor(device) {
    const max = maxFor(device)
    return max > 0 ? Math.round(curFor(device) * 100 / max) : 0
  }
  function cacheLevel(device, cur, max) {
    const next = Object.assign({}, deviceLevels)
    const previous = next[device] || { cur: 0, max: 1 }
    next[device] = {
      cur: cur === undefined ? previous.cur : cur,
      max: max === undefined ? previous.max : max
    }
    deviceLevels = next
  }
  function applyBrightness(device, target) {
    if (!device) return
    const max = maxFor(device)
    const value = Math.max(Math.round(max * 0.05), Math.min(max, target))
    cacheLevel(device, value, undefined)
    if (_setDevice) {
      const pending = Object.assign({}, _pendingSets)
      pending[device] = value
      _pendingSets = pending
      return
    }
    _setDevice = device
    brightnessSetProc.exec(["brightnessctl", "--device", device, "set", String(value)])
  }
  function nudgeBar(direction) {
    const device = barDevice
    if (!device) return
    applyBrightness(device, curFor(device) + Math.max(1, Math.round(maxFor(device) * 0.05)) * direction)
  }

  // -- Monitor discovery --------------------------------------------------
  property bool _refreshAgain: false
  property bool _persistAfterRefresh: false
  property bool _rememberAfterRefresh: false

  function refreshDisplays() {
    if (changeBusy) {
      _refreshAgain = true
      return
    }
    if (monitorsProc.running) {
      _refreshAgain = true
      return
    }
    _refreshAgain = false
    monitorsProc.exec(["hyprctl", "monitors", "all", "-j"])
  }

  function _parseModes(values) { return DS.parseModes(values) }
  function _readMonitor(raw, inventory) { return DS.readMonitor(raw, inventory) }
  function _internalName(items) { return DS.internalName(items || displays, backlightMap) }
  function _isInternal(name) { return name === _internalName() }
  function _detectMode(items) { return DS.detectMode(items, backlightMap) }
  function _logicalWidth(monitor) { return DS.logicalWidth(monitor) }
  function _logicalHeight(monitor) { return DS.logicalHeight(monitor) }
  function _monitorExpectation(monitor) { return DS.monitorExpectation(monitor) }
  function _layoutValid(items) { return DS.layoutValid(items) }
  function _defaultExtendedLayout(items) { return DS.defaultExtendedLayout(items, _internalName(items)) }
  function _extendedLayout(items) { return DS.extendedLayout(items, extendPositions, _internalName(items)) }
  function _rememberExtended(items) {
    const next = Object.assign({}, extendPositions)
    for (const monitor of items) next[monitor.name] = { x: Math.round(monitor.x), y: Math.round(monitor.y) }
    extendPositions = next
  }
  function _parkingPositions(items, names) { return DS.parkingPositions(items, names) }
  function _loadExtendedPositions(text) { extendPositions = DS.loadExtendedPositions(text) }

  function selectDisplay(index) {
    if (index >= 0 && index < displays.length) selectedIdx = index
  }

  // -- Sequenced monitor intent with compositor readback ------------------
  property var _queuedChange: null
  property var _activeChange: null

  function _luaString(value) { return DS.luaString(value) }
  function _monitorRule(monitor, patch) { return DS.monitorRule(monitor, patch) }

  function _submitMonitorChange(lua, nextDisplays, mode, recoverShell, saveLayout) {
    if (!lua) return
    if (nextDisplays) displays = nextDisplays
    if (mode) currentMode = mode
    changeError = ""
    _queuedChange = {
      steps: Array.isArray(lua) ? lua.slice() : [{ command: lua, expected: null }],
      stepIndex: 0,
      persist: true,
      saveLayout: !!saveLayout,
      recoverShell: !!recoverShell
    }
    _runQueuedChange()
  }

  function _runQueuedChange() {
    if (changeBusy || !_queuedChange) return
    _activeChange = _queuedChange
    _queuedChange = null
    changeBusy = true
    if (_activeChange.recoverShell) {
      // Spawn independently before changing outputs; Hyprland can briefly
      // remove every Wayland output and terminate this Quickshell process.
      shellRecoveryProc.exec(["sh", "-c", "setsid sh -c 'sleep 3; pgrep -x quickshell >/dev/null || setsid nohup quickshell >/dev/null 2>&1 </dev/null &' </dev/null >/dev/null 2>&1 &"])
    }
    _startMonitorStep()
  }

  function _startMonitorStep() {
    if (!_activeChange || _activeChange.stepIndex >= _activeChange.steps.length) return
    monitorChangeProc.exec(["hyprctl", "eval", _activeChange.steps[_activeChange.stepIndex].command])
  }

  function _advanceMonitorStep() {
    _activeChange.stepIndex += 1
    if (_activeChange.stepIndex < _activeChange.steps.length) {
      monitorStepTimer.restart()
      return
    }
    _persistAfterRefresh = !!_activeChange.persist
    _rememberAfterRefresh = !!_activeChange.saveLayout
    _activeChange = null
    _finishMonitorSequence()
  }

  function _checkMonitorStep() {
    const step = _activeChange ? _activeChange.steps[_activeChange.stepIndex] : null
    if (!step || !step.expected) {
      _advanceMonitorStep()
      return
    }
    monitorCheckAttempts = 0
    monitorCheckProc.exec(["hyprctl", "monitors", "all", "-j"])
  }

  function _monitorStepReadback(text) {
    const step = _activeChange ? _activeChange.steps[_activeChange.stepIndex] : null
    if (!step || !step.expected) return
    let actual = null
    try {
      const values = JSON.parse(String(text))
      const raw = values.find(item => String(item.name) === step.expected.name)
      if (raw) actual = _readMonitor(raw, values)
    } catch (error) {}
    const expected = step.expected
    const settled = actual && (expected.disabled
      ? actual.disabled
      : expected.mirrorOf !== "none"
        ? !actual.disabled && actual.mirrorOf === expected.mirrorOf
      : !actual.disabled
        && actual.x === expected.x && actual.y === expected.y
        && actual.width === expected.width && actual.height === expected.height
        && Math.abs(actual.scale - expected.scale) < 0.001
        && actual.mirrorOf === expected.mirrorOf)
    if (settled) {
      _advanceMonitorStep()
      return
    }
    if (monitorCheckAttempts++ < 12) {
      monitorCheckTimer.restart()
      return
    }
    changeError = "Hyprland did not settle " + expected.name + " at the requested position."
    _persistAfterRefresh = false
    _activeChange = null
    _finishMonitorSequence()
  }

  function applyDisplayMode(mode) {
    const selected = selectedDisplay
    if (!selected || !mode || changeBusy) return
    const next = displays.map(monitor => Object.assign({}, monitor))
    const changed = Object.assign({}, selected, {
      width: Number(mode.width), height: Number(mode.height), refresh: Number(mode.refresh)
    })
    next[selectedIdx] = changed
    _submitMonitorChange(_monitorRule(changed), next, "", false)
  }

  function applyScale(name, scale) {
    const index = displays.findIndex(monitor => monitor.name === name)
    if (index < 0 || changeBusy) return
    const next = displays.map(monitor => Object.assign({}, monitor))
    next[index].scale = Number(scale)
    _submitMonitorChange(_monitorRule(next[index]), next, "", false)
  }

  function setDisplayPosition(name, x, y) {
    const index = displays.findIndex(monitor => monitor.name === name)
    if (index < 0 || changeBusy || currentMode !== "extend") return
    const next = displays.map(monitor => Object.assign({}, monitor))
    next[index].x = Math.round(x)
    next[index].y = Math.round(y)
    if (!_layoutValid(next)) {
      changeError = "Displays cannot overlap. Drag the screen beside another display."
      return
    }
    _submitMonitorChange(_monitorRule(next[index]), next, "", false, true)
  }

  function applyMode(mode) {
    if (changeBusy || !["extend", "mirror", "external"].includes(mode) || mode === currentMode) return
    const current = displays.map(monitor => Object.assign({}, monitor))
    const internal = _internalName(current)
    const laptop = current.find(monitor => monitor.name === internal)
    const externals = current.filter(monitor => monitor.name !== internal)
    if (!laptop || (!externals.length && mode !== "extend")) return

    // Only an explicit arrangement edit replaces the saved Extend layout.
    // Mirroring and External mode may change the compositor's coordinates.
    if (!current.every(monitor => monitor.name in extendPositions)
        && currentMode === "extend" && current.every(monitor => !monitor.disabled && monitor.mirrorOf === "none")
        && _layoutValid(current)) _rememberExtended(current)
    const layout = _extendedLayout(current)
    const layoutByName = ({})
    for (const monitor of layout) layoutByName[monitor.name] = monitor
    const next = current.map(monitor => Object.assign({}, monitor))
    const targetLaptop = next.find(monitor => monitor.name === internal)
    const targetExternals = next.filter(monitor => monitor.name !== internal)
    const steps = []
    const add = (monitor, patch) => steps.push({
      command: _monitorRule(monitor, patch || { enable: true, clearMirror: true }),
      expected: _monitorExpectation(monitor)
    })
    const parks = _parkingPositions(current, externals.map(monitor => monitor.name).concat([internal]))

    if (mode === "external") {
      // First unmirror and park every output that might currently share a
      // mirrored position. Then arrange external outputs in a row before
      // disabling the internal panel.
      for (const monitor of targetExternals) {
        const park = parks[monitor.name]
        Object.assign(monitor, { x: park.x, y: park.y, disabled: false, mirrorOf: "none" })
        add(monitor, { enable: true, clearMirror: true })
      }
      const laptopPark = parks[internal]
      Object.assign(targetLaptop, { x: laptopPark.x, y: laptopPark.y, disabled: false, mirrorOf: "none" })
      add(targetLaptop, { enable: true, clearMirror: true })
      let x = 0
      for (const monitor of targetExternals) {
        monitor.x = Math.round(x); monitor.y = 0
        add(monitor, { enable: true, clearMirror: true })
        x += _logicalWidth(monitor)
      }
      targetLaptop.disabled = true
      targetLaptop.mirrorOf = "none"
      add(targetLaptop, {})
    } else if (mode === "mirror") {
      const ref = laptop.disabled ? layoutByName[internal] : laptop
      // An active source already has a stable input coordinate space. Leave
      // it in place; only stage outputs when the source must be re-enabled.
      if (laptop.disabled) {
        for (const monitor of targetExternals) {
          const park = parks[monitor.name]
          Object.assign(monitor, { x: park.x, y: park.y, disabled: false, mirrorOf: "none" })
          add(monitor, { enable: true, clearMirror: true })
        }
      }
      Object.assign(targetLaptop, { x: ref.x, y: ref.y, disabled: false, mirrorOf: "none" })
      if (laptop.disabled) add(targetLaptop, { enable: true, clearMirror: true })
      const pointer = "hl.dispatch(hl.dsp.focus({ monitor = " + _luaString(internal) + " })); "
        + "hl.dispatch(hl.dsp.cursor.move({ x = " + Math.round(ref.x + _logicalWidth(ref) / 2)
        + ", y = " + Math.round(ref.y + _logicalHeight(ref) / 2) + " }))"
      steps.push({ command: pointer, expected: null })
      for (const monitor of targetExternals) {
        Object.assign(monitor, { x: ref.x, y: ref.y, disabled: false, mirrorOf: internal })
        // A mirrored output is intentionally colocated with its source.
        add(monitor, { enable: true })
      }
      steps.push({ command: pointer, expected: null })
    } else {
      // Break any mirror relationship while the external outputs are safely
      // separated, then restore the last valid extended arrangement.
      for (const monitor of targetExternals) {
        const park = parks[monitor.name]
        Object.assign(monitor, { x: park.x, y: park.y, disabled: false, mirrorOf: "none" })
        add(monitor, { enable: true, clearMirror: true })
      }
      Object.assign(targetLaptop, layoutByName[internal], { disabled: false, mirrorOf: "none" })
      add(targetLaptop, { enable: true, clearMirror: true })
      for (const monitor of targetExternals) {
        const ref = layoutByName[monitor.name]
        Object.assign(monitor, { x: ref.x, y: ref.y, disabled: false, mirrorOf: "none" })
        add(monitor, { enable: true, clearMirror: true })
      }
    }
    _submitMonitorChange(steps, next, mode, true)
  }

  function _finishMonitorChange(exitCode) {
    const output = String(monitorChangeProc.stderrText || monitorChangeProc.stdoutText || "").trim()
    const rejected = /error|failed|invalid|unknown|not found/i.test(output)
    if (exitCode !== 0 || rejected) {
      changeError = output || "Hyprland could not apply that display change."
      _persistAfterRefresh = false
      _activeChange = null
      _finishMonitorSequence()
      return
    }

    _checkMonitorStep()
  }

  function _finishMonitorSequence() {
    changeBusy = false
    if (_queuedChange) {
      _runQueuedChange()
      return
    }
    refreshDisplays()
  }

  function _persistSettings() {
    const lines = []
    for (const name of Object.keys(extendPositions).sort()) {
      const pos = extendPositions[name]
      lines.push("-- kmdot-extend-position: " + name + "|" + pos.x + "|" + pos.y)
    }
    lines.push("return {")
    for (let i = 0; i < displays.length; i++) {
      const monitor = displays[i]
      lines.push("  " + _monitorRule(monitor).replace(/^hl\.monitor\(/, "").replace(/\)$/, "") + (i < displays.length - 1 ? "," : ""))
    }
    lines.push("}")
    settingsFile.setText(lines.join("\n") + "\n")
  }

  // -- Backlight discovery and polling ------------------------------------
  function detectBacklights() { backlightScanProc.exec(["sh", "-c",
    "for dev in /sys/class/backlight/*/; do " +
    "name=$(basename \"$dev\"); target=$(readlink -f \"${dev}device\" 2>/dev/null); " +
    "connector=$(echo \"$target\" | grep -oP 'card\\d+-\\K[A-Za-z0-9-]+$'); " +
    "[ -n \"$connector\" ] && echo \"$connector $name\"; done"])
  }

  Component.onCompleted: {
    detectBacklights()
    refreshDisplays()
  }

  onDisplaysChanged: {
    if (selectedIdx >= displays.length) selectedIdx = 0
  }

  Timer {
    interval: 4000
    repeat: true
    running: root.monitorsActive
    onTriggered: root.refreshDisplays()
  }
  Timer {
    interval: 700
    repeat: true
    running: true
    onTriggered: {
      const devices = Object.keys(root.backlightMap).map(connector => root.backlightMap[connector])
      if (!devices.length || backlightGetProc.running) return
      root._pollIdx = root._pollIdx % devices.length
      root._gettingDevice = devices[root._pollIdx++]
      backlightGetProc.exec(["brightnessctl", "--device", root._gettingDevice, "get"])
    }
  }

  Process {
    id: monitorsProc
    stdout: StdioCollector {
      onStreamFinished: {
        if (root.changeBusy) {
          root._refreshAgain = true
          return
        }
        if (root._refreshAgain) {
          root._refreshAgain = false
          root.refreshDisplays()
          return
        }
        try {
          const incoming = JSON.parse(String(this.text))
          const previousName = root.selectedName
          root.displays = incoming.map(raw => root._readMonitor(raw, incoming))
          const index = root.displays.findIndex(monitor => monitor.name === previousName)
          if (index >= 0) root.selectedIdx = index
          root.currentMode = root._detectMode(root.displays)
          if (root._rememberAfterRefresh) {
            root._rememberAfterRefresh = false
            if (root.currentMode === "extend" && root._layoutValid(root.displays))
              root._rememberExtended(root.displays)
          }
          if (root._persistAfterRefresh) {
            root._persistAfterRefresh = false
            root._persistSettings()
          }
        } catch (error) {
          root.changeError = "Could not read the connected display layout."
        }
      }
    }
  }
  Process {
    id: monitorChangeProc
    property string stdoutText: ""
    property string stderrText: ""
    stdout: StdioCollector { onStreamFinished: monitorChangeProc.stdoutText = String(this.text) }
    stderr: StdioCollector { onStreamFinished: monitorChangeProc.stderrText = String(this.text) }
    onStarted: { stdoutText = ""; stderrText = "" }
    onExited: function(exitCode) { root._finishMonitorChange(exitCode) }
  }
  Process {
    id: monitorCheckProc
    stdout: StdioCollector {
      onStreamFinished: root._monitorStepReadback(this.text)
    }
    onExited: function(exitCode) {
      if (exitCode !== 0) root._monitorStepReadback("")
    }
  }
  Timer {
    id: monitorStepTimer
    interval: 175
    repeat: false
    onTriggered: root._startMonitorStep()
  }
  property int monitorCheckAttempts: 0
  Timer {
    id: monitorCheckTimer
    interval: 175
    repeat: false
    onTriggered: {
      if (root._activeChange) monitorCheckProc.exec(["hyprctl", "monitors", "all", "-j"])
    }
  }
  Process { id: shellRecoveryProc }
  Process { id: backlightScanProc; stdout: StdioCollector {
    onStreamFinished: {
      const next = {}
      for (const line of String(this.text).trim().split("\n")) {
        const parts = line.trim().split(/\s+/)
        if (parts.length === 2) next[parts[0]] = parts[1]
      }
      root.backlightMap = next
      const devices = Object.values(next).filter(device => !(device in root.deviceLevels))
      root._maxQueue = root._maxQueue.concat(devices)
      root._pumpBacklightMax()
    }
  } }
  Process {
    id: backlightGetProc
    stdout: StdioCollector {
      onStreamFinished: {
        const value = parseInt(String(this.text).replace(/[^0-9]/g, "")) || 0
        if (root._gettingDevice && root._setDevice !== root._gettingDevice)
          root.cacheLevel(root._gettingDevice, value, undefined)
      }
    }
  }
  Process {
    id: backlightMaxProc
    onExited: root._pumpBacklightMax()
    stdout: StdioCollector {
      onStreamFinished: {
        const value = parseInt(String(this.text).replace(/[^0-9]/g, "")) || 1
        if (root._maxDevice) root.cacheLevel(root._maxDevice, undefined, value)
      }
    }
  }
  function _pumpBacklightMax() {
    if (backlightMaxProc.running || !_maxQueue.length) return
    _maxDevice = _maxQueue[0]
    _maxQueue = _maxQueue.slice(1)
    backlightMaxProc.exec(["brightnessctl", "--device", _maxDevice, "max"])
  }
  Process {
    id: brightnessSetProc
    onExited: {
      const devices = Object.keys(root._pendingSets)
      if (!devices.length) { root._setDevice = ""; return }
      const device = devices[devices.length - 1]
      const target = root._pendingSets[device]
      const pending = Object.assign({}, root._pendingSets)
      delete pending[device]
      root._pendingSets = pending
      root._setDevice = device
      exec(["brightnessctl", "--device", device, "set", String(target)])
    }
  }
  FileView {
    id: settingsFile
    path: Quickshell.env("HOME") + "/.config/kmdot/display-settings.lua"
    watchChanges: false
    onLoaded: root._loadExtendedPositions(settingsFile.text())
  }
}
