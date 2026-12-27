import QtQuick
import Quickshell
import Quickshell.Io
import qs
import "../components"
import "../components/usageformat.js" as UsageFmt

PopupBase {
  id: root
  sockName: "kmdot-subscription-quotas"
  cardWidth: 448
  // Keep the header and tab strip stationary across pages and refreshes.
  cardMinHeight: 587
  cardMaxHeight: cardMinHeight
  property int page: 0
  readonly property bool refreshing: discovery.running || (page === 0 ? plans.refreshing : activity.loading)
  property var installed: null
  property bool discoveryFailed: false

  function refreshItems() { discover(false) }

  function discover(force) {
    if (discovery.running) return
    discovery.forceRefresh = force
    discovery.exec(["node", activity.helper, "--list"])
  }

  Process {
    id: discovery
    property bool forceRefresh: false
    stdout: StdioCollector {
      onStreamFinished: {
        const result = UsageFmt.parseAgents(String(this.text), activity.selectedAgent)
        root.discoveryFailed = !result.ok
        if (JSON.stringify(root.installed) !== JSON.stringify(result.agents))
          root.installed = result.agents
        activity.selectedAgent = result.agents.length ? result.selectedAgent : ""
        if (!root.opened || !result.ok) return
        if (root.page === 0) plans.refreshQuotas(discovery.forceRefresh)
        else activity.loadReport(discovery.forceRefresh)
      }
    }
  }

  function showPage(index) {
    page = index
    if (opened) refreshItems()
    else open()
  }

  onPresentationVisibleChanged: if (!presentationVisible) page = 0

  focusItem: navigation
  Item {
    id: navigation
    Keys.onDownPressed: if (root.page !== 0) activity.openPicker()
    Keys.onLeftPressed: root.showPage((root.page + 2) % 3)
    Keys.onRightPressed: root.showPage((root.page + 1) % 3)
  }

  // Existing activity shortcuts target the same window, not a second popup.
  SocketServer {
    active: true
    path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/kmdot-opencode-usage.sock"
    handler: Socket {
      onConnectedChanged: if (connected) {
        if (root.opened && root.page !== 0) root.close()
        else root.showPage(1)
      }
    }
  }

  Item {
    width: parent.width
    height: 32
    PopupHeader {
      width: implicitWidth
      anchors.verticalCenter: parent.verticalCenter
      title: "AI usage"
      role: "heading"
      icon: R1Icon { iconName: "ai-agent"; font.pixelSize: Tokens.textHeading; color: Tokens.primary }
    }
    Label {
      anchors.right: refreshAction.left
      anchors.rightMargin: 8
      anchors.verticalCenter: parent.verticalCenter
      role: "hint"
      text: root.page === 0 || !activity.report ? "" : "Updated " + Qt.formatDateTime(new Date(activity.report.generatedAt), "h:mm AP")
    }
    HeaderAction {
      id: refreshAction
      anchors { right: parent.right; rightMargin: 36; verticalCenter: parent.verticalCenter }
      iconName: "refresh"
      Accessible.name: "Refresh AI usage"
      busy: root.refreshing
      enabled: !busy
      onClicked: root.discover(true)
    }
  }

  Row {
    width: parent.width
    spacing: 8
    Repeater {
      id: tabs
      model: ["Plans", "Daily", "Models"]
      delegate: PillButton {
        required property int index
        required property string modelData
        width: (parent.width - 16) / 3
        text: modelData
        textSize: 13
        filled: true
        active: root.page === index
        onClicked: root.showPage(index)
        Keys.onLeftPressed: tabs.itemAt((index + 2) % 3).forceActiveFocus()
        Keys.onRightPressed: tabs.itemAt((index + 1) % 3).forceActiveFocus()
      }
    }
  }

  Label {
    width: parent.width
    role: "hint"
    wrapMode: Text.WordWrap
    visible: root.installed !== null && (root.page === 0 ? !plans.providers.length : !root.installed.length)
    text: root.discoveryFailed ? "Could not check installed agents"
      : root.page === 0 ? "Install Codex or Antigravity to see plan usage." : "No supported agents installed."
  }
  PlanUsage {
    id: plans
    width: parent.width
    visible: root.page === 0
    providers: (root.installed || []).filter(agent => agent.id === "codex" || agent.id === "antigravity")
  }
  AgentActivity {
    id: activity
    width: parent.width
    visible: root.page !== 0 && agents.length > 0
    modelsView: root.page === 2
    agents: root.installed || []
    onCheckAgents: root.discover(false)
  }
}
