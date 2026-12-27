pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs
import "../components"
import "../components/usageformat.js" as Usage

Column {
  id: root
  required property AiUsageState usageState
  required property bool modelsView
  readonly property var report: usageState.report
  readonly property bool showCost: !!report && report.total.costAvailable !== false
  readonly property string tokens: report ? Usage.formatTokens(report.total.tokens) + " tokens" : ""
  spacing: 16

  function openPicker() {
    if (!picker.count) return
    picker.forceActiveFocus(Qt.TabFocusReason)
    picker.popup.open()
  }

  RowLayout {
    width: parent.width
    ChoicePicker {
      id: picker
      Layout.preferredWidth: 184
      model: root.usageState.agents
      textRole: "name"
      valueRole: "id"
      currentIndex: model.findIndex(agent => agent.id === root.usageState.selected)
      popup.onAboutToShow: root.usageState.discover()
      onActivated: {
        root.usageState.selected = currentValue
        root.usageState.refresh()
      }
    }
    Label { Layout.alignment: Qt.AlignRight; role: "hint"; text: "Last 7 days" }
  }

  Label { role: "error"; visible: !!text; width: parent.width; text: root.usageState.reportError }
  Row {
    visible: root.usageState.busy && !root.report
    spacing: 10
    LoadingSpinner { color: Tokens.primary; size: 20; running: parent.visible }
    Label { role: "hint"; text: "Loading activity…"; anchors.verticalCenter: parent.verticalCenter }
  }
  Column {
    visible: !!root.report
    spacing: 6
    Label {
      text: root.showCost ? Usage.formatCost(root.report.total.cost) : root.tokens
      font.pixelSize: Tokens.textDisplay
      font.weight: Font.DemiBold
    }
    Label { role: "caption"; text: root.showCost ? root.tokens : "Cost unavailable" }
  }

  // Only instantiate the visible breakdown. Both use the same cached report.
  Loader {
    width: parent.width
    active: root.visible && !!root.report
    sourceComponent: root.modelsView ? table : chart
  }

  Component {
    id: chart
    Rectangle {
      id: plot
      implicitHeight: 298
      radius: 12
      color: Tokens.surfaceContainer
      readonly property string metric: root.report?.dayMetric || "tokens"
      readonly property real maximum: Usage.maxDayTokens(root.report)
      Label {
        x: 14; y: 14
        role: "section"
        text: plot.metric === "steps" ? "Steps by day" : "Tokens by day"
      }
      Row {
        anchors { fill: parent; margins: 14; topMargin: 38 }
        Repeater {
          id: days
          model: root.report?.days || []
          delegate: Item {
            id: day
            required property var modelData
            required property int index
            readonly property real amount: modelData[plot.metric] || 0
            width: parent.width / Math.max(1, days.count)
            height: parent.height
            HoverHandler { id: hover }
            Rectangle {
              anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 24 }
              width: 32
              height: Math.max(3, (day.height - 68) * day.amount / plot.maximum)
              radius: 8
              color: day.index === days.count - 1 ? Tokens.primary : Tokens.primaryContainer
            }
            Label {
              role: "caption"
              anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
              text: day.modelData.label
            }
            Rectangle {
              visible: hover.hovered
              x: Math.max(-day.x, Math.min(day.parent.width - day.x - width, (day.width - width) / 2))
              width: value.implicitWidth + 20
              height: 34
              radius: 8
              color: Tokens.surfaceContainerHigh
              Label { id: value; role: "section"; anchors.centerIn: parent; text: Usage.formatTokens(day.amount) + " " + plot.metric }
            }
          }
        }
      }
    }
  }

  Component {
    id: table
    Rectangle {
      implicitHeight: rows.implicitHeight + 16
      radius: 12
      color: Tokens.surfaceContainer
      Column {
        id: rows
        x: 14; y: 8
        width: parent.width - 28
        Label { visible: !entries.count; role: "hint"; text: "No model activity in the last 7 days" }
        ModelRow { visible: entries.count > 0 }
        Repeater {
          id: entries
          model: root.report?.models || []
          delegate: ModelRow { required property var modelData; entry: modelData }
        }
      }
    }
  }

  component ModelRow: Item {
    id: row
    property var entry: null
    readonly property string role: entry ? "body" : "hint"
    width: parent.width
    height: entry ? 42 : 30
    Rectangle { visible: !!row.entry; width: parent.width; height: 1; color: Tokens.outlineVariant }
    RowLayout {
      anchors.fill: parent
      spacing: 0
      Label {
        Layout.fillWidth: true
        elide: Text.ElideRight
        role: row.role
        text: row.entry ? Usage.formatModelName(row.entry.model) : "Model"
      }
      Label {
        Layout.preferredWidth: 80
        horizontalAlignment: Text.AlignRight
        role: row.role
        font.weight: row.entry ? Font.DemiBold : Font.Normal
        text: row.entry ? Usage.formatTokens(row.entry.tokens) : "Tokens"
      }
      Label {
        Layout.preferredWidth: 82
        visible: root.showCost
        horizontalAlignment: Text.AlignRight
        role: row.role
        text: row.entry ? Usage.formatCost(row.entry.cost) : "Cost"
      }
    }
  }
}
