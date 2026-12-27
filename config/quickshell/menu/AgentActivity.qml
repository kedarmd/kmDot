import QtQuick
import QtQuick.Controls.Basic as Controls
import Quickshell
import Quickshell.Io
import qs
import "../components"
import "../components/usageformat.js" as UsageFmt

Column {
  id: root
  spacing: 16
  property bool modelsView: false
  required property var agents
  signal checkAgents()
  property string selectedAgent: "opencode"
  property string requestAgent: ""
  property var reports: ({})
  readonly property var report: reports[selectedAgent] || null
  readonly property bool loading: usageProc.running
  readonly property string helper: Quickshell.env("HOME") + "/.config/kmdot/quickshell/scripts/agent-usage.mjs"
  property string errorText: ""
  readonly property string metric: report?.dayMetric || "tokens"
  property var hoveredDay: null
  property real hoveredX: 0
  onReportChanged: hoveredDay = null
  onModelsViewChanged: hoveredDay = null

  function openPicker() {
    if (!agents.length) return
    picker.forceActiveFocus(Qt.TabFocusReason)
    picker.popup.open()
  }

  function loadReport(force) {
    if (usageProc.running || !agents.some(agent => agent.id === selectedAgent)) return
    errorText = ""
    if (!force && report && Date.now() - report.generatedAt < 60000) return
    requestAgent = selectedAgent
    usageProc.exec(["node", helper, requestAgent])
  }

  Process {
    id: usageProc
    stdout: StdioCollector {
      onStreamFinished: {
        const result = UsageFmt.parseReport(String(this.text))
        if (result.report) root.reports = Object.assign({}, root.reports, { [root.requestAgent]: result.report })
        if (root.selectedAgent === root.requestAgent) root.errorText = result.errorText
      }
    }
    onExited: if (root.selectedAgent !== root.requestAgent) Qt.callLater(() => root.loadReport(false))
  }

  Item {
    width: parent.width
    height: 36
    visible: root.agents.length > 0

    Controls.ComboBox {
      id: picker
      width: 184
      height: parent.height
      model: root.agents
      textRole: "name"
      currentIndex: root.agents.findIndex(agent => agent.id === root.selectedAgent)
      onActivated: function(index) {
        root.selectedAgent = root.agents[index].id
        root.errorText = ""
        root.loadReport(false)
      }
      onVisibleChanged: if (!visible) popup.close()
      leftPadding: 12
      rightPadding: 34
      contentItem: Label {
        text: picker.displayText
        verticalAlignment: Text.AlignVCenter
        font.weight: Font.DemiBold
      }
      indicator: R1Icon {
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        iconName: "chevron-down"
        rotation: picker.popup.visible ? 180 : 0
        color: Tokens.on_surface_variant
      }
      background: Rectangle {
        radius: 8
        color: picker.hovered || picker.down ? Tokens.surfaceContainerHigh : Tokens.surfaceContainer
        border.width: picker.visualFocus ? 2 : 0
        border.color: Colors.focus
      }
      delegate: Controls.ItemDelegate {
        id: option
        required property int index
        required property var modelData
        width: picker.popup.availableWidth
        height: 36
        highlighted: picker.highlightedIndex === index
        readonly property bool chosen: picker.currentIndex === index
        contentItem: Label {
          text: option.modelData.name
          verticalAlignment: Text.AlignVCenter
          font.weight: option.chosen ? Font.DemiBold : Font.Normal
        }
        R1Icon {
          anchors.right: parent.right
          anchors.rightMargin: 10
          anchors.verticalCenter: parent.verticalCenter
          visible: option.chosen
          iconName: "check"
          color: Tokens.primary
        }
        background: Rectangle {
          radius: 8
          color: option.highlighted ? Tokens.surfaceContainerHighest : Tokens.surfaceContainerHigh
        }
      }
      popup: Controls.Popup {
        onAboutToShow: root.checkAgents()
        y: picker.height + 6
        width: picker.width
        padding: 6
        implicitHeight: menuList.contentHeight + 2 * padding
        contentItem: ListView {
          id: menuList
          model: picker.delegateModel
          currentIndex: picker.highlightedIndex
          interactive: false
        }
        background: Rectangle {
          radius: 12
          color: Tokens.surfaceContainerHigh
          border.color: Tokens.outlineVariant
        }
      }
    }
    Label {
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      role: "hint"
      text: "Last 7 days"
    }
  }

  Label { role: "error"; visible: text !== ""; width: parent.width; text: root.errorText; wrapMode: Text.WordWrap }
  Row {
    visible: root.loading && !root.report
    spacing: 10
    LoadingSpinner { color: Tokens.primary; size: 20; running: root.visible && root.loading }
    Label { role: "hint"; text: "Loading activity…"; anchors.verticalCenter: parent.verticalCenter }
  }

  Column {
    visible: !!root.report
    width: parent.width
    spacing: 6
    Label {
      text: !root.report ? "" : root.report.total.costAvailable === false
        ? UsageFmt.formatTokens(root.report.total.tokens) + " tokens" : UsageFmt.formatCost(root.report.total.cost)
      font.pixelSize: Tokens.textDisplay
      font.weight: Font.DemiBold
    }
    Label {
      role: "caption"
      text: !root.report ? "" : root.report.total.costAvailable === false
        ? "Cost unavailable" : UsageFmt.formatTokens(root.report.total.tokens) + " tokens"
    }
  }

  Rectangle {
    visible: !!root.report && !root.modelsView
    width: parent.width
    height: 298
    radius: 12
    color: Tokens.surfaceContainer
    Label {
      id: chartTitle
      x: 14
      y: 14
      role: "section"
      text: root.metric === "steps" ? "Steps by day" : "Tokens by day"
    }
    Item {
      id: activityChart
      anchors {
        top: chartTitle.bottom
        topMargin: 8
        left: parent.left
        right: parent.right
        bottom: parent.bottom
        margins: 14
      }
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
              height: Math.max(3, (activityChart.height - 68) * (modelData[root.metric] || 0) / activityChart.maximum)
              radius: 8
              color: root.report && modelData.date === root.report.days[root.report.days.length - 1].date ? Tokens.primary : Tokens.primaryContainer
            }
            Label {
              role: "caption"
              anchors.horizontalCenter: parent.horizontalCenter
              anchors.bottom: parent.bottom
              text: modelData.label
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
        color: Tokens.surfaceContainerHigh
        Label {
          id: tooltipValue
          role: "section"
          color: Tokens.on_surface
          anchors.centerIn: parent
          text: root.hoveredDay ? UsageFmt.formatTokens(root.hoveredDay[root.metric] || 0) + " " + root.metric : ""
        }
      }
    }
  }

  Label {
    visible: root.modelsView && !!root.report && !root.report.models.length
    role: "hint"
    text: "No model activity in the last 7 days"
  }
  Rectangle {
    id: table
    visible: root.modelsView && !!root.report && root.report.models.length > 0
    width: parent.width
    height: rows.implicitHeight + 16
    radius: 12
    color: Tokens.surfaceContainer
    readonly property bool showCost: !!root.report && root.report.total.costAvailable !== false

    Column {
      id: rows
      x: 14
      y: 8
      width: parent.width - 28
      Row {
        width: parent.width
        height: 30
        Label { width: parent.width - 80 - (table.showCost ? 82 : 0); role: "hint"; text: "Model"; anchors.verticalCenter: parent.verticalCenter }
        Label { width: 80; role: "hint"; text: "Tokens"; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter }
        Label { width: 82; visible: table.showCost; role: "hint"; text: "Cost"; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter }
      }
      Repeater {
        model: root.modelsView && root.report ? root.report.models : []
        delegate: Item {
          required property var modelData
          width: rows.width
          height: 42
          Rectangle { width: parent.width; height: 1; color: Tokens.outlineVariant }
          Row {
            width: parent.width
            anchors.verticalCenter: parent.verticalCenter
            Label {
              width: parent.width - 80 - (table.showCost ? 82 : 0)
              text: UsageFmt.formatModelName(modelData.model)
              elide: Text.ElideRight
            }
            Label {
              width: 80
              horizontalAlignment: Text.AlignRight
              text: UsageFmt.formatTokens(modelData.tokens)
              font.weight: Font.DemiBold
            }
            Label {
              width: 82
              visible: table.showCost
              horizontalAlignment: Text.AlignRight
              text: UsageFmt.formatCost(modelData.cost)
            }
          }
        }
      }
    }
  }
}
