import QtQuick
import Quickshell
import Quickshell.Io
import qs
import "../components"
import "../components/usageformat.js" as UsageFmt

PopupBase {
  id: root
  sockName: "kmdot-opencode-usage"
  cardWidth: 424
  cardRadius: 20
  cardBorderWidth: 1
  cardBorderColor: Colors.outline_variant
  cardMinHeight: 576
  tabNavigation: true

  property int tab: 0
  property int tabDirection: 1
  property var report: null
  property string errorText: ""
  property var agents: []
  property string selectedAgent: "opencode"
  property bool loading: false
  property bool agentMenuOpen: false
  property int hoveredAgentIndex: -1
  property string requestAgent: ""
  property var hoveredDay: null
  property real hoveredX: 0
  onAgentMenuOpenChanged: if (!root.agentMenuOpen) root.hoveredAgentIndex = -1

  function switchTab(index) {
    if (root.tab === index) return
    const direction = index > root.tab ? 1 : -1
    root.tabDirection = direction
    if (index === 1) {
      modelPage.x = modelPage.width * direction
      root.tab = index
      dailyContent.x = -dailyContent.width * direction
      modelPage.x = 0
    } else {
      dailyContent.x = dailyContent.width * direction
      root.tab = index
      modelPage.x = -modelPage.width * direction
      dailyContent.x = 0
    }
  }

  function navigateTab(direction) {
    root.switchTab((root.tab + direction + 2) % 2)
  }

  function refreshItems() {
    report = null
    errorText = ""
    loading = true
    if (usageProc.running) return
    requestAgent = selectedAgent
    usageProc.exec(["sh", "-c", "node \"$HOME/.config/kmdot/quickshell/scripts/agent-usage.mjs\" \"" + root.requestAgent + "\""])
  }

  function selectAgent(id) {
    agentMenuOpen = false
    if (id === selectedAgent) return
    selectedAgent = id
    refreshItems()
  }

  function loadAgents(text) {
    const res = UsageFmt.parseAgents(text, selectedAgent)
    agents = res.agents
    selectedAgent = res.selectedAgent
    if (res.ok) refreshItems()
  }

  function applyReport(text) {
    if (requestAgent !== selectedAgent) { refreshItems(); return }
    loading = false
    const res = UsageFmt.parseReport(text)
    report = res.report
    errorText = res.errorText
  }

  Process {
    id: usageProc
    stdout: StdioCollector { onStreamFinished: root.applyReport(String(this.text)) }
    onExited: if (root.requestAgent !== root.selectedAgent) root.refreshItems()
  }
  Process {
    id: agentsProc
    command: ["sh", "-c", "node \"$HOME/.config/kmdot/quickshell/scripts/agent-usage.mjs\" --list"]
    running: root.opened
    stdout: StdioCollector { onStreamFinished: root.loadAgents(String(this.text)) }
  }

  PopupHeader {
    title: UsageFmt.agentName(root.agents, root.selectedAgent) + " usage"
    role: "heading"
    icon: R1Icon { glyph: "\uf121"; font.pixelSize: Tokens.textHeading; color: Tokens.primary }
  }

  Item {
    id: agentSelector
    width: parent.width
    height: 34
    z: root.agentMenuOpen ? 10 : 0
    Rectangle {
      id: agentSelectorButton
      width: parent.width
      height: 34
      radius: 8
      color: Tokens.surfaceContainer
      border.width: 1
      border.color: root.agentMenuOpen ? Colors.focus : Tokens.outlineVariant
      R1Icon { anchors.left: parent.left; anchors.leftMargin: 14; anchors.verticalCenter: parent.verticalCenter; glyph: "\uf121"; color: Tokens.on_surface_variant; font.pixelSize: Tokens.textBody }
      Label { anchors.left: parent.left; anchors.leftMargin: 38; anchors.verticalCenter: parent.verticalCenter; text: UsageFmt.agentName(root.agents, root.selectedAgent) }
      R1Icon {
        anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
        glyph: "\uf078"; color: Tokens.on_surface_variant; font.pixelSize: Tokens.textBody
        rotation: root.agentMenuOpen ? 180 : 0
        Behavior on rotation { NumberAnimation { duration: Tokens.motionFast; easing.type: Tokens.motionEasing } }
      }
      MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.agentMenuOpen = !root.agentMenuOpen }
    }
    Rectangle {
      id: agentMenu
      visible: root.agentMenuOpen || opacity > 0
      width: parent.width
      height: menuContent.implicitHeight + 12
      y: 40
      radius: 12
      color: Tokens.surfaceContainerHigh
      border.width: 1
      border.color: Tokens.outlineVariant
      clip: true
      opacity: root.agentMenuOpen ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Tokens.motionFast; easing.type: Tokens.motionEasing } }
      Column {
        id: menuContent
        anchors.fill: parent
        anchors.margins: 6
        Repeater {
          model: root.agents
          delegate: Item {
            required property var modelData
            required property int index
            width: menuContent.width
            height: 34
            readonly property bool chosen: root.selectedAgent === modelData.id
            readonly property bool hovered: root.hoveredAgentIndex === index
            Rectangle {
              anchors.fill: parent
              radius: 8
              color: parent.hovered || (parent.chosen && root.hoveredAgentIndex < 0) ? Tokens.surfaceContainer : "transparent"
            }
            Label { anchors.left: parent.left; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter; text: modelData.name; color: parent.chosen ? Tokens.on_surface : Tokens.on_surface_variant }
            R1Icon { anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; visible: parent.chosen; glyph: "\uf00c"; color: Tokens.primary; font.pixelSize: Tokens.textBody }
            MouseArea {
              anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
              onEntered: root.hoveredAgentIndex = index
              onExited: if (root.hoveredAgentIndex === index) root.hoveredAgentIndex = -1
              onClicked: root.selectAgent(modelData.id)
            }
            Rectangle { visible: index < root.agents.length - 1; anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.leftMargin: 10; anchors.rightMargin: 10; height: 1; color: Tokens.outlineVariant; opacity: 0.45 }
          }
        }
      }
    }
  }

  Row {
    width: parent.width
    spacing: 8
    PillButton { width: (parent.width - 8) / 2; text: "Daily"; textSize: 13; filled: true; active: root.tab === 0; onClicked: root.switchTab(0) }
    PillButton { width: (parent.width - 8) / 2; text: "Models"; textSize: 13; filled: true; active: root.tab === 1; onClicked: root.switchTab(1) }
  }

  Label { role: "error"; visible: root.errorText !== ""; width: parent.width; text: root.errorText; wrapMode: Text.WordWrap }
  Row {
    visible: root.loading && root.errorText === ""
    width: parent.width
    height: 46
    spacing: 10
    LoadingSpinner {
      color: Tokens.primary
      anchors.verticalCenter: parent.verticalCenter
      size: 20
      running: root.opened && root.loading
    }
    Label { role: "hint"; text: "Loading " + UsageFmt.agentName(root.agents, root.selectedAgent) + " usage…"; anchors.verticalCenter: parent.verticalCenter }
  }

  Item {
    id: usagePages
    width: parent.width
    height: Math.max(dailyContent.implicitHeight, modelPage.height)
    visible: !!root.report
    clip: true

    Column {
      id: dailyContent
      visible: !!root.report
      height: implicitHeight
      width: parent.width
      spacing: 8
      Behavior on x { NumberAnimation { duration: Tokens.motionEmphasized; easing.type: Tokens.motionEasing } }

      Label {
        width: parent.width
        text: root.report ? (root.report.total.costAvailable === false ? UsageFmt.formatTokens(root.report.total.tokens) + " tokens" : UsageFmt.formatCost(root.report.total.cost)) : "—"
        font.pixelSize: Tokens.textDisplay
        font.weight: Font.DemiBold
      }
      Label {
        role: "caption"
        width: parent.width
        text: root.report ? (root.report.total.costAvailable === false ? "in the last 7 days · cost unavailable" : UsageFmt.formatTokens(root.report.total.tokens) + " tokens in the last 7 days") : ""
      }
      Label {
        role: "hint"
        width: parent.width
        text: root.report && root.report.weeklyLimit ? "Weekly plan usage · " + root.report.weeklyLimit.usedPercent + "%" : "Daily activity · tokens"
      }
      Item {
        id: activityChart
        width: parent.width
        height: 180
        readonly property real maximum: UsageFmt.maxDayTokens(root.report)
        Row {
          anchors.fill: parent
          Repeater {
            model: root.report ? root.report.days : []
            delegate: Item {
              required property var modelData
              width: activityChart.width / Math.max(1, root.report ? root.report.days.length : 7)
              height: activityChart.height
              Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 24
                width: 32
                height: Math.max(3, 112 * modelData.tokens / activityChart.maximum)
                radius: 8
                color: modelData.date === root.report.days[root.report.days.length - 1].date ? Tokens.primary : Tokens.primaryContainer
              }
              Label {
                role: "caption"
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                text: modelData.label.slice(0, 1)
              }
              HoverHandler {
                onHoveredChanged: {
                  if (hovered) {
                    root.hoveredDay = modelData
                    root.hoveredX = parent.mapToItem(activityChart, parent.width / 2, 0).x
                  } else if (root.hoveredDay === modelData) {
                    root.hoveredDay = null
                  }
                }
              }
            }
          }
        }
        Rectangle {
          visible: root.hoveredDay !== null
          z: 10
          x: Math.max(0, Math.min(activityChart.width - width, root.hoveredX - width / 2))
          y: 2
          width: tooltipValue.implicitWidth + 20
          height: 34
          radius: 8
          color: Tokens.surfaceContainer
          Label {
            id: tooltipValue
            role: "section"
            color: Tokens.on_surface
            anchors.centerIn: parent
            text: root.hoveredDay ? UsageFmt.formatTokens(root.hoveredDay.tokens || 0) + " tokens" : ""
          }
        }
      }
    }

    ScrollList {
      id: modelPage
      visible: !!root.report
      minHeight: 0
      maxHeight: 300
      Behavior on x { NumberAnimation { duration: Tokens.motionEmphasized; easing.type: Tokens.motionEasing } }
      Component.onCompleted: modelPage.x = modelPage.width

      Repeater {
        model: root.report ? root.report.models : []
        delegate: ListCard {
          required property var modelData
          title: UsageFmt.formatModelName(modelData.model)
          subtitle: UsageFmt.formatTokens(modelData.tokens) + " tokens · " + UsageFmt.formatCost(modelData.cost)
          leading: R1Icon { glyph: "\uf120"; font.pixelSize: Tokens.textHeading; color: Tokens.on_surface_variant; anchors.centerIn: parent }
        }
      }
    }
  }

  bottomContent: Item {
    width: parent.width
    height: 34
    Column {
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      Label { role: "hint"; text: root.tab === 0 ? UsageFmt.formatUpdated(root.report ? root.report.generatedAt : 0) : "7-day total" }
      Label {
        visible: root.tab === 1
        text: root.report ? UsageFmt.formatTokens(root.report.total.tokens) + " tokens · " + (root.report.total.costAvailable === false ? "cost unavailable" : UsageFmt.formatCost(root.report.total.cost)) : "—"
        font.weight: Font.DemiBold
      }
    }
    PillButton {
      visible: root.tab === 0
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      width: 120
      text: "Refresh"
      filled: true
      enabled: !usageProc.running && !root.loading
      onClicked: root.refreshItems()
    }
  }
}
