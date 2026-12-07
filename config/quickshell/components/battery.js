// Pure battery helpers: percent normalisation, icon level, history parsing,
// downsampling and graph math. No Qt dependencies, so node can test it.
function percentOf(p) {
  if (p === undefined || p === null || isNaN(p)) return 0
  if (p <= 1.5) p = p * 100
  return Math.max(0, Math.min(100, Math.round(p)))
}

// Nerd Font battery family has decile glyphs; "battery-empty" at 0.
function iconName(percent) {
  if (percent <= 0) return "battery-empty"
  return "battery-" + Math.min(100, Math.max(10, Math.round(percent / 10) * 10))
}

// Lines are "<epoch> <pct> <...>", newest first. Returns oldest-first points.
function parseHistory(lines) {
  const pts = []
  for (const line of lines) {
    const parts = String(line).trim().split(/\s+/)
    if (parts.length < 3) continue
    const epoch = parseInt(parts[0], 10)
    const pct = parseFloat(parts[1])
    if (!isFinite(epoch) || !isFinite(pct)) continue
    pts.push({ epoch: epoch, pct: pct })
  }
  return pts.reverse()
}

function downsample(pts, cap) {
  cap = cap || 90
  if (pts.length <= cap) return pts
  const step = Math.ceil(pts.length / cap)
  const out = []
  for (let i = 0; i < pts.length; i += step) out.push(pts[i])
  out.push(pts[pts.length - 1])
  return out
}

// Plot rectangle inside a canvas of the given size.
function plotArea(width, height) {
  const L = 2, R = 2, T = 8, B = 8
  return { left: L, top: T, width: width - L - R, height: height - T - B }
}

function xForEpoch(pts, epoch, area) {
  const t0 = pts[0].epoch
  const span = Math.max(1, pts[pts.length - 1].epoch - t0)
  return area.left + (epoch - t0) / span * area.width
}

function yForPct(pct, area) {
  return area.top + (100 - pct) / 100 * area.height
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { percentOf, iconName, parseHistory, downsample, plotArea, xForEpoch, yForPct }
}
