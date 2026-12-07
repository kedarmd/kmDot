// Pure display inventory parsing, layout validation/placement, and Hyprland
// monitor Lua rule builders. Stateless and Qt-free so node --test can run it.

function parseModes(values) {
  const modes = {}
  for (const raw of values || []) {
    const match = /^(\d+)x(\d+)@([\d.]+)Hz$/.exec(String(raw))
    if (!match) continue
    const mode = { width: Number(match[1]), height: Number(match[2]), refresh: Number(match[3]) }
    modes[mode.width + "x" + mode.height + "@" + mode.refresh.toFixed(2)] = mode
  }
  return Object.keys(modes).map(key => modes[key]).sort((a, b) =>
    (b.width * b.height - a.width * a.height) || b.refresh - a.refresh)
}

function readMonitor(raw, inventory) {
  const modes = parseModes(raw.availableModes)
  let width = Number(raw.width) || 0
  let height = Number(raw.height) || 0
  let refresh = Number(raw.refreshRate) || 60
  if (width <= 0 || height <= 0) {
    const fallback = modes.length ? modes[0] : null
    if (fallback) {
      width = fallback.width
      height = fallback.height
      refresh = fallback.refresh
    }
  }
  let mirrorOf = raw.mirrorOf === undefined || raw.mirrorOf === null ? "none" : String(raw.mirrorOf)
  if (mirrorOf !== "none" && mirrorOf !== "") {
    const source = (inventory || []).find(item => String(item.id) === mirrorOf || String(item.name) === mirrorOf)
    if (source) mirrorOf = String(source.name)
  } else mirrorOf = "none"
  return {
    name: String(raw.name),
    colorPreset: String(raw.colorManagementPreset || "srgb"),
    width: width,
    height: height,
    refresh: refresh,
    modes: modes,
    x: Number(raw.x) || 0,
    y: Number(raw.y) || 0,
    scale: Number(raw.scale) || 1,
    focused: !!raw.focused,
    disabled: !!raw.disabled,
    mirrorOf: mirrorOf
  }
}

function internalName(items, backlightMap) {
  const monitors = items || []
  for (const monitor of monitors)
    if (/^(eDP|LVDS|DSI)/i.test(monitor.name)) return monitor.name
  if (backlightMap) {
    for (const monitor of monitors)
      if (monitor.name in backlightMap) return monitor.name
  }
  return monitors.length ? monitors[0].name : "eDP-1"
}

function detectMode(items, backlightMap) {
  const internal = internalName(items, backlightMap)
  if (items.some(monitor => !monitor.disabled && monitor.mirrorOf !== "none")) return "mirror"
  const laptop = items.find(monitor => monitor.name === internal)
  if (laptop && laptop.disabled && items.some(monitor => monitor.name !== internal && !monitor.disabled)) return "external"
  return "extend"
}

function logicalWidth(monitor) { return monitor.width / (monitor.scale || 1) }
function logicalHeight(monitor) { return monitor.height / (monitor.scale || 1) }

function monitorExpectation(monitor) {
  return {
    name: monitor.name,
    width: monitor.width,
    height: monitor.height,
    x: Math.round(monitor.x),
    y: Math.round(monitor.y),
    scale: monitor.scale,
    disabled: !!monitor.disabled,
    mirrorOf: monitor.mirrorOf || "none"
  }
}

function layoutValid(items) {
  const active = items.filter(monitor => !monitor.disabled && (!monitor.mirrorOf || monitor.mirrorOf === "none"))
  for (let i = 0; i < active.length; i++) {
    const a = active[i]
    for (let j = i + 1; j < active.length; j++) {
      const b = active[j]
      const apart = a.x + logicalWidth(a) <= b.x || b.x + logicalWidth(b) <= a.x
        || a.y + logicalHeight(a) <= b.y || b.y + logicalHeight(b) <= a.y
      if (!apart) return false
    }
  }
  return true
}

function defaultExtendedLayout(items, internal) {
  const ordered = items.map(monitor => Object.assign({}, monitor))
    .sort((a, b) => Number(b.name === internal) - Number(a.name))
  let x = 0
  for (const monitor of ordered) {
    monitor.x = x
    monitor.y = 0
    monitor.disabled = false
    monitor.mirrorOf = "none"
    x += logicalWidth(monitor)
  }
  return items.map(monitor => ordered.find(item => item.name === monitor.name))
}

function extendedLayout(items, extendPositions, internal) {
  const hasSaved = items.every(monitor => monitor.name in extendPositions)
  if (hasSaved) {
    const saved = items.map(monitor => Object.assign({}, monitor, {
      x: Number(extendPositions[monitor.name].x),
      y: Number(extendPositions[monitor.name].y),
      disabled: false,
      mirrorOf: "none"
    }))
    if (layoutValid(saved)) return saved
  }
  const current = items.map(monitor => Object.assign({}, monitor, { disabled: false, mirrorOf: "none" }))
  if (layoutValid(current)) return current
  return defaultExtendedLayout(items, internal)
}

function parkingPositions(items, names) {
  let x = 0
  for (const monitor of items) x = Math.max(x, monitor.x + logicalWidth(monitor))
  x += 256
  const positions = {}
  for (const name of names) {
    const monitor = items.find(item => item.name === name)
    positions[name] = { x: Math.ceil(x), y: 0 }
    x += logicalWidth(monitor) + 64
  }
  return positions
}

function loadExtendedPositions(text) {
  const result = {}
  const regex = /^-- kmdot-extend-position: ([^|\n]+)\|(-?\d+)\|(-?\d+)$/gm
  let match
  while ((match = regex.exec(String(text))) !== null)
    result[match[1]] = { x: Number(match[2]), y: Number(match[3]) }
  return result
}

function luaString(value) { return JSON.stringify(String(value)) }

function monitorRule(monitor, patch) {
  const fields = [
    "output = " + luaString(monitor.name),
    "mode = " + luaString(monitor.width + "x" + monitor.height + "@" + Number(monitor.refresh).toFixed(2)),
    "position = " + luaString(Math.round(monitor.x) + "x" + Math.round(monitor.y)),
    "scale = " + Number(monitor.scale)
  ]
  if (monitor.disabled) fields.push("disabled = true")
  else if (patch && patch.enable) fields.push("disabled = false")
  if (monitor.mirrorOf && monitor.mirrorOf !== "none") fields.push("mirror = " + luaString(monitor.mirrorOf))
  else if (patch && patch.clearMirror) fields.push('mirror = ""')
  return "hl.monitor({ " + fields.join(", ") + " })"
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    parseModes, readMonitor, internalName, detectMode,
    logicalWidth, logicalHeight, monitorExpectation,
    layoutValid, defaultExtendedLayout, extendedLayout,
    parkingPositions, loadExtendedPositions, luaString, monitorRule
  }
}
