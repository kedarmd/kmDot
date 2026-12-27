import QtQuick
import Quickshell
import Quickshell.Io
import qs
import "../components"
import "../components/format.js" as Format

PopupBase {
  id: root
  sockName: "kmdot-subscription-quotas"
  cardWidth: 448
  // Keep the header and tab strip stationary across pages and refreshes.
  cardMinHeight: 587
  cardMaxHeight: cardMinHeight
  property int page: 0
  AiUsageState { id: usage; opened: root.opened; showingPlans: root.page === 0 }

  function refreshItems() { usage.discover() }

  function showPage(index) {
    page = index
    if (opened) usage.refresh()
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
      text: usage.updatedAt ? "Updated " + Format.formatHourMinute(usage.updatedAt / 1000) : ""
    }
    HeaderAction {
      id: refreshAction
      anchors { right: parent.right; rightMargin: 36; verticalCenter: parent.verticalCenter }
      iconName: "refresh"
      Accessible.name: "Refresh AI usage"
      busy: usage.busy
      enabled: !busy
      onClicked: usage.discover(true)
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
    visible: text !== ""
    text: usage.discoveryError || (usage.busy ? ""
      : usage.showingPlans && !usage.plans.length ? "Install Codex or Antigravity to see plan usage."
      : !usage.agents.length ? "No supported agents installed." : "")
  }
  PlanUsage { width: parent.width; visible: usage.showingPlans; providers: usage.plans }
  AgentActivity {
    id: activity
    width: parent.width
    visible: !usage.showingPlans && usage.agents.length > 0
    modelsView: root.page === 2
    usageState: usage
  }
}
