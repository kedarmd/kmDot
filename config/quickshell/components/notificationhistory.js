// Pure notification history grouping and serialization helpers.
// Stateless and Qt-free so node --test can exercise them directly.

function buildGroups(entries, prevGroups, keepOpenOrder) {
  const map = {}
  const order = []
  for (let i = entries.length - 1; i >= 0; i--) {
    const n = entries[i]
    const key = n.appName || "(unknown)"
    if (!map[key]) {
      map[key] = {
        appName: key,
        appIcon: n.appIcon || "",
        desktopEntry: n.desktopEntry || "",
        entries: [],
        expanded: false
      }
      order.push(key)
    }
    map[key].appIcon = n.appIcon || ""
    map[key].desktopEntry = n.desktopEntry || ""
    map[key].entries.push({
      liveId: n.liveId,
      appName: n.appName,
      summary: n.summary,
      body: n.body,
      urgency: n.urgency,
      hasInlineReply: !!n.hasInlineReply,
      timestamp: n.timestamp
    })
  }

  const oldExpanded = {}
  for (let i = 0; i < (prevGroups || []).length; i++)
    oldExpanded[prevGroups[i].appName] = prevGroups[i].expanded

  const groups = []
  for (let i = 0; i < order.length; i++) {
    const g = map[order[i]]
    g.entries.reverse()
    g.expanded = Object.prototype.hasOwnProperty.call(oldExpanded, g.appName)
      ? oldExpanded[g.appName]
      : false
    groups.push(g)
  }

  groups.sort((a, b) => {
    const aTime = a.entries.length ? a.entries[0].timestamp : 0
    const bTime = b.entries.length ? b.entries[0].timestamp : 0
    return bTime - aTime
  })

  if (keepOpenOrder && prevGroups && prevGroups.length) {
    const prevOrder = prevGroups.map(g => g.appName)
    groups.sort((a, b) => {
      const ai = prevOrder.indexOf(a.appName), bi = prevOrder.indexOf(b.appName)
      return (ai < 0 ? prevOrder.length : ai) - (bi < 0 ? prevOrder.length : bi)
    })
  }
  return groups
}

function parseSavedHistory(content, maxHistory, nowMs) {
  if (!content) return []
  try {
    const arr = JSON.parse(content)
    if (!Array.isArray(arr)) return []
    const now = nowMs !== undefined ? nowMs : Date.now()
    const out = []
    for (let i = 0; i < arr.length && out.length < maxHistory; i++) {
      const n = arr[i]
      if (!n || typeof n !== "object") continue
      out.push({
        liveId: -1,
        appName: n.appName || "",
        appIcon: n.appIcon || "",
        desktopEntry: n.desktopEntry || "",
        summary: n.summary || "",
        body: n.body || "",
        urgency: n.urgency === undefined ? 1 : n.urgency,
        timestamp: n.timestamp || now
      })
    }
    return out
  } catch (e) {
    return []
  }
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { buildGroups, parseSavedHistory }
}
