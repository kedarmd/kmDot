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

if (typeof module !== "undefined" && module.exports) {
  module.exports = { formatClock, formatDuration, formatHourMinute }
}
