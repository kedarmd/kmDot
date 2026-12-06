// Pure system-monitor data helpers: CPU trend history, process table parsing,
// and filter/slice logic. Stateless and Qt-free for node --test.

function appendHistory(values, percent, cap) {
  if (percent < 0) return values
  const limit = cap || 30
  const next = values.slice()
  next.push(percent)
  if (next.length > limit) next.shift()
  return next
}

function parseProcesses(text) {
  const rows = []
  String(text || "").trim().split("\n").forEach(line => {
    const parts = line.split("\t")
    if (parts.length < 4) return
    rows.push({
      cpu: parseFloat(parts[0]) || 0,
      mem: parseFloat(parts[1]) || 0,
      pid: parseInt(parts[2], 10) || 0,
      name: parts.slice(3).join(" ").trim()
    })
  })
  return rows
}

function filterProcesses(processes, query, filterMode, defaultCap) {
  const q = String(query || "").trim().toLowerCase()
  if (!q) return filterMode ? processes : processes.slice(0, defaultCap || 4)
  return processes.filter(p => String(p.name || "").toLowerCase().includes(q))
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { appendHistory, parseProcesses, filterProcesses }
}
