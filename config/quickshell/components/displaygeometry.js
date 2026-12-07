// Pure display layout geometry for DisplayPopup. No Qt dependencies, so node can test it.
function logicalWidth(display) {
  return display.width / (display.scale || 1)
}

function logicalHeight(display) {
  return display.height / (display.scale || 1)
}

function visualPosition(display, displays, currentMode) {
  if (currentMode !== "mirror") return { x: display.x, y: display.y }
  let x = 0
  const ordered = displays.slice().sort((a, b) => a.name.localeCompare(b.name))
  for (const item of ordered) {
    if (item.name === display.name) return { x: x, y: 0 }
    x += logicalWidth(item) + 48
  }
  return { x: x, y: 0 }
}

function bounds(displays, currentMode) {
  if (!displays || !displays.length) return { minX: 0, minY: 0, width: 1, height: 1 }
  const first = visualPosition(displays[0], displays, currentMode)
  let minX = first.x, minY = first.y
  let maxX = minX, maxY = minY
  for (const display of displays) {
    const pos = visualPosition(display, displays, currentMode)
    minX = Math.min(minX, pos.x)
    minY = Math.min(minY, pos.y)
    maxX = Math.max(maxX, pos.x + logicalWidth(display))
    maxY = Math.max(maxY, pos.y + logicalHeight(display))
  }
  return { minX: minX, minY: minY, width: Math.max(1, maxX - minX), height: Math.max(1, maxY - minY) }
}

function mapScale(b, canvasWidth, canvasHeight) {
  return Math.min(
    Math.max(1, canvasWidth - 24) / b.width,
    Math.max(1, canvasHeight - 24) / b.height
  )
}

function mapX(display, displays, currentMode, canvasWidth, canvasHeight) {
  const b = bounds(displays, currentMode)
  const factor = mapScale(b, canvasWidth, canvasHeight)
  return (canvasWidth - b.width * factor) / 2 + (visualPosition(display, displays, currentMode).x - b.minX) * factor
}

function mapY(display, displays, currentMode, canvasWidth, canvasHeight) {
  const b = bounds(displays, currentMode)
  const factor = mapScale(b, canvasWidth, canvasHeight)
  return (canvasHeight - b.height * factor) / 2 + (visualPosition(display, displays, currentMode).y - b.minY) * factor
}

function tileWidth(display, displays, currentMode, canvasWidth, canvasHeight) {
  return logicalWidth(display) * mapScale(bounds(displays, currentMode), canvasWidth, canvasHeight)
}

function tileHeight(display, displays, currentMode, canvasWidth, canvasHeight) {
  return logicalHeight(display) * mapScale(bounds(displays, currentMode), canvasWidth, canvasHeight)
}

function commitDropPosition(name, visualX, visualY, displays, currentMode, canvasWidth, canvasHeight) {
  const moving = displays.find(display => display.name === name)
  if (!moving) return null
  const b = bounds(displays, currentMode)
  const factor = mapScale(b, canvasWidth, canvasHeight)
  const movingW = logicalWidth(moving) * factor
  const movingH = logicalHeight(moving) * factor
  const movingCenterX = visualX + movingW / 2
  const movingCenterY = visualY + movingH / 2

  let target = null, nearest = Number.MAX_VALUE
  for (const display of displays) {
    if (display.name === name) continue
    const pos = visualPosition(display, displays, currentMode)
    const tx = (canvasWidth - b.width * factor) / 2 + (pos.x - b.minX) * factor
    const ty = (canvasHeight - b.height * factor) / 2 + (pos.y - b.minY) * factor
    const dx = movingCenterX - (tx + logicalWidth(display) * factor / 2)
    const dy = movingCenterY - (ty + logicalHeight(display) * factor / 2)
    const distance = dx * dx + dy * dy
    if (distance < nearest) { nearest = distance; target = display }
  }
  if (!target) return null

  const originX = (canvasWidth - b.width * factor) / 2 - b.minX * factor
  const originY = (canvasHeight - b.height * factor) / 2 - b.minY * factor
  const logicalX = (visualX - originX) / factor
  const logicalY = (visualY - originY) / factor
  const targetPos = visualPosition(target, displays, currentMode)
  const targetCenterX = (canvasWidth - b.width * factor) / 2 + (targetPos.x - b.minX) * factor + logicalWidth(target) * factor / 2
  const targetCenterY = (canvasHeight - b.height * factor) / 2 + (targetPos.y - b.minY) * factor + logicalHeight(target) * factor / 2
  const dx = movingCenterX - targetCenterX
  const dy = movingCenterY - targetCenterY

  if (Math.abs(dx) >= Math.abs(dy)) {
    return {
      x: dx >= 0 ? target.x + logicalWidth(target) : target.x - logicalWidth(moving),
      y: Math.round(logicalY)
    }
  }
  return {
    x: Math.round(logicalX),
    y: dy >= 0 ? target.y + logicalHeight(target) : target.y - logicalHeight(moving)
  }
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    logicalWidth,
    logicalHeight,
    visualPosition,
    bounds,
    mapScale,
    mapX,
    mapY,
    tileWidth,
    tileHeight,
    commitDropPosition
  }
}
