// Pure formatting and payload shaping for AI agent usage popups.
// No Qt/QML dependencies so Node can test it directly.
function formatTokens(value) {
  const compact = function(amount) {
    return amount >= 10 ? String(Math.round(amount)) : amount.toFixed(1).replace(/\.0$/, "")
  }
  if (value >= 1000000000) return compact(value / 1000000000) + "B"
  if (value >= 1000000) return compact(value / 1000000) + "M"
  if (value >= 1000) return compact(value / 1000) + "K"
  return String(Math.round(value || 0))
}

function formatCost(value) {
  return "$" + Number(value || 0).toFixed(2)
}

function formatModelName(value) {
  return String(value || "Unknown model")
    .replace(/[\/_-]+/g, " ")
    .replace(/\b\w/g, function(character) { return character.toUpperCase() })
}

function formatUpdated(value) {
  if (!value) return "Updated just now"
  return "Updated " + new Date(value).toLocaleTimeString(undefined, { hour: "numeric", minute: "2-digit" })
}

function agentName(agents, id) {
  return agents?.find(agent => agent.id === id)?.name || "AI agent"
}

function parseAgents(text, currentSelected) {
  try {
    const { agents } = JSON.parse(text)
    if (Array.isArray(agents)) {
      const selected = agents.find(agent => agent.id === currentSelected) || agents[0]
      return { ok: true, agents, selectedAgent: selected?.id || "" }
    }
  } catch (_) { /* Failed discovery is distinct from an empty installation. */ }
  return { ok: false, agents: [], selectedAgent: currentSelected }
}

function parseReport(text) {
  if (!String(text || "").trim()) return { report: null, errorText: "Could not read usage data" }
  try {
    const report = JSON.parse(text)
    if (report.ok) return { report, errorText: "" }
    return { report: null, errorText: report.error || "Could not load usage" }
  } catch (_) {
    return { report: null, errorText: "Could not parse usage data" }
  }
}

// Local Codex snapshots can arrive before live data. Never roll a cache back or
// mark an old reading as fresh on a failed request.
function parseQuota(line, previous) {
  const failure = { snapshot: previous, errorText: "Could not read quota data" }
  try {
    const next = JSON.parse(line)
    if (next.error) return { snapshot: previous, errorText: next.error }
    if (!Array.isArray(next.rows) || !next.rows.length || !Number.isFinite(next.updatedAt)) return failure
    return { snapshot: next.updatedAt > (previous.updatedAt || 0) ? next : previous, errorText: "" }
  } catch (_) { return failure }
}

function maxDayTokens(report) {
  const metric = report?.dayMetric || "tokens"
  return (report?.days || []).reduce((max, day) => Math.max(max, day[metric] || 0), 1)
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    formatTokens, formatCost, formatModelName, formatUpdated,
    agentName, parseAgents, parseReport, parseQuota, maxDayTokens
  }
}
