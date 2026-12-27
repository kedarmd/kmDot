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
  const found = (agents || []).find(function(agent) { return agent.id === id })
  return found ? found.name : "AI agent"
}

function parseAgents(text, currentSelected) {
  try {
    const parsed = JSON.parse(String(text).trim())
    const agents = parsed.agents || []
    let selected = currentSelected
    if (!agents.some(function(agent) { return agent.id === selected }) && agents.length) {
      selected = agents[0].id
    }
    return { ok: true, agents: agents, selectedAgent: selected }
  } catch (e) {
    return { ok: false, agents: [], selectedAgent: currentSelected }
  }
}

function parseReport(text) {
  const trimmed = String(text || "").trim()
  if (trimmed === "") return { report: null, errorText: "Could not read usage data" }
  try {
    const parsed = JSON.parse(trimmed)
    return {
      report: parsed.ok ? parsed : null,
      errorText: parsed.ok ? "" : (parsed.error || "Could not load usage")
    }
  } catch (e) {
    return { report: null, errorText: "Could not parse usage data" }
  }
}

function maxDayTokens(report) {
  let max = 1
  const days = report && report.days ? report.days : []
  for (let i = 0; i < days.length; i++) max = Math.max(max, days[i][report.dayMetric || "tokens"] || 0)
  return max
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    formatTokens, formatCost, formatModelName, formatUpdated,
    agentName, parseAgents, parseReport, maxDayTokens
  }
}
