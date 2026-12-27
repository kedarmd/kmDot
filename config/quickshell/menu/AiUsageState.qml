pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "../components"
import "../components/usageformat.js" as Usage

// One owner per popup. Changing pages never discards results or restarts a running check.
Item {
  id: root
  visible: false
  required property bool opened
  required property bool showingPlans
  readonly property string scripts: Quickshell.env("HOME") + "/.config/kmdot/quickshell/scripts/"
  readonly property int freshness: 60000
  property var agents: []
  property string selected: "opencode"
  property var reports: ({})
  property string reportError: ""
  onSelectedChanged: reportError = ""
  property string discoveryError: ""
  readonly property var report: reports[selected] || null
  readonly property var plans: [codex, antigravity].filter(plan => plan.installed)
  readonly property bool busy: discovery.running || (showingPlans ? plans.some(p => p.running) : activity.running)
  readonly property double updatedAt: showingPlans
    ? plans.reduce((latest, p) => Math.max(latest, p.snapshot.updatedAt || 0), 0) : report?.generatedAt || 0

  function discover(force = false) {
    if (discovery.running) return
    discovery.forceRefresh = force
    discovery.exec(["node", scripts + "agent-usage.mjs", "--list"])
  }

  function refresh(force = false) {
    if (!opened || discovery.running || discoveryError) return
    if (showingPlans) {
      for (const plan of plans) plan.refresh(force)
    } else if (selected && !activity.running && agents.some(a => a.id === selected)) {
      if (!force && report && Date.now() - report.generatedAt < freshness) return
      reportError = ""
      activity.agent = selected
      activity.exec(["node", scripts + "agent-usage.mjs", selected])
    }
  }

  Process {
    id: discovery
    property bool forceRefresh: false
    stdout: StdioCollector { id: installed }
    onExited: {
      const result = Usage.parseAgents(installed.text, root.selected)
      root.discoveryError = result.ok ? "" : "Could not check installed agents"
      if (!result.ok) return
      if (root.agents.map(a => a.id).join() !== result.agents.map(a => a.id).join()) root.agents = result.agents
      root.selected = result.selectedAgent
      root.refresh(forceRefresh)
    }
  }

  Process {
    id: activity
    property string agent
    stdout: StdioCollector { id: output }
    onExited: {
      const result = Usage.parseReport(output.text)
      if (result.report) root.reports = Object.assign({}, root.reports, { [agent]: result.report })
      if (agent === root.selected) root.reportError = result.errorText
      else root.refresh()
    }
  }

  JsonState {
    path: Quickshell.statePath("subscription-quotas.json")
    adapter: JsonAdapter {
      id: cache
      property var codex: ({})
      property var snapshot: ({}) // Existing Antigravity cache key.
    }
  }

  component PlanRequest: Process {
    id: request
    required property string provider
    required property string cacheKey
    readonly property var installed: root.agents.find(a => a.id === provider)
    readonly property var snapshot: cache[cacheKey] || ({})
    property double attemptedAt: 0
    property string error: ""

    function refresh(force) {
      const lastLive = provider === "codex" && !snapshot.live ? 0 : snapshot.updatedAt || 0
      if (running || !installed || (!force && Date.now() - Math.max(attemptedAt, lastLive) < root.freshness)) return
      attemptedAt = Date.now()
      error = ""
      const args = ["node", root.scripts + "subscription-quotas.mjs", provider]
      if (provider === "codex") args.push("--live")
      exec(args)
    }

    stdout: SplitParser {
      onRead: line => {
        if (!line.trim()) return
        const result = Usage.parseQuota(line, request.snapshot)
        if (result.snapshot !== request.snapshot) cache[request.cacheKey] = result.snapshot
        request.error = result.errorText
      }
    }
    onExited: code => { if (code !== 0) request.error = "Could not refresh quota" }
  }
  PlanRequest { id: codex; provider: "codex"; cacheKey: "codex" }
  PlanRequest { id: antigravity; provider: "antigravity"; cacheKey: "snapshot" }
}
