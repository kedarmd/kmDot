// Pure time/duration formatting shared by the battery popup, bar tooltip and
// media player. No Qt dependencies, so node can test it.
function pad2(n) { return (n < 10 ? "0" : "") + n }

// Playback clock: 3:07 or 1:02:03. Negative/NaN clamp to 0.
function formatClock(value) {
  const seconds = Math.max(0, Math.floor(Number(value) || 0))
  const minutes = Math.floor(seconds / 60)
  const rem = pad2(seconds % 60)
  if (minutes >= 60) return Math.floor(minutes / 60) + ":" + pad2(minutes % 60) + ":" + rem
  return minutes + ":" + rem
}

// Compact span: "<1m", "42m", "2h", "1h 5m". Empty string for none.
function formatDuration(s) {
  if (!s || s <= 0) return ""
  const m = Math.round(s / 60)
  if (m <= 0) return "<1m"
  if (m < 60) return m + "m"
  const h = Math.floor(m / 60)
  const rem = m % 60
  return h + "h" + (rem > 0 ? " " + rem + "m" : "")
}

// 12-hour wall clock for an epoch in seconds: "7:05 PM".
function formatHourMinute(epoch) {
  const d = new Date(epoch * 1000)
  let h = d.getHours()
  const m = d.getMinutes()
  const ampm = h >= 12 ? "PM" : "AM"
  h = h % 12
  if (h === 0) h = 12
  return h + ":" + pad2(m) + " " + ampm
}

// Relative time since ts (epoch ms): "now", "5m", "2h", "3d" (+ optional suffix like " ago").
function relativeTime(ts, nowMs, suffix) {
  const now = nowMs !== undefined ? nowMs : Date.now()
  const sfx = suffix || ""
  const diff = Math.floor((now - ts) / 1000)
  if (diff < 60) return "now"
  if (diff < 3600) return Math.floor(diff / 60) + "m" + sfx
  if (diff < 86400) return Math.floor(diff / 3600) + "h" + sfx
  return Math.floor(diff / 86400) + "d" + sfx
}

// Verbose relative time for epoch seconds: "Just now", "5 minutes ago", "1 hour ago".
function relativeTimeLong(epoch, nowMs) {
  const now = Math.floor((nowMs !== undefined ? nowMs : Date.now()) / 1000)
  const delta = Math.max(0, now - epoch)
  if (delta < 60) return "Just now"
  const units = [[3600, 60, "minute"], [86400, 3600, "hour"], [Infinity, 86400, "day"]]
  for (const u of units) {
    if (delta < u[0]) {
      const n = Math.floor(delta / u[1])
      return n + " " + u[2] + (n === 1 ? "" : "s") + " ago"
    }
  }
  return ""
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { formatClock, formatDuration, formatHourMinute, relativeTime, relativeTimeLong }
}
