import QtQuick
import qs
import "../components"

// Shared shell for the Wi-Fi and Bluetooth dropdowns: one header row (icon,
// title, refresh / add actions, master switch), then offline / loading / list
// states and an error line. Concrete radios supply only data and wording.
PopupBase {
  id: root
  cardRadius: 20
  cardBorderWidth: 1
  cardBorderColor: Colors.outline_variant
  cardMinHeight: !root.radioEnabled || root.loading ? 280 : 0
  escapeCloses: true

  // ---- adapter contract ----
  property alias headerIcon: header.icon
  property bool radioEnabled: false
  property bool toggleEnabled: true
  property var model: []
  property Component rowDelegate: null
  property string emptyText: ""
  property bool loading: false
  property string offlineIcon: ""
  property string offlineTitle: ""
  property string errorText: ""
  property bool refreshBusy: false
  property bool addEnabled: true
  property real listMaxHeight: 360
  signal toggleRequested()
  signal addRequested()

  component HeaderAction: Rectangle {
    id: action
    property string iconName: ""
    property string glyph: ""
    property bool busy: false
    property bool enabled: true
    signal clicked()
    width: 32; height: 32; radius: 8
    opacity: action.enabled ? 1 : 0.38
    color: hit.containsMouse && action.enabled ? Colors.surface_alt : "transparent"
    activeFocusOnTab: action.enabled
    border.width: action.activeFocus ? 2 : 0
    border.color: Colors.focus
    Keys.onReturnPressed: if (action.enabled) action.clicked()
    Keys.onEnterPressed: if (action.enabled) action.clicked()
    Keys.onSpacePressed: if (action.enabled) action.clicked()
    R1Icon {
      visible: !action.busy
      anchors.centerIn: parent
      iconName: action.iconName
      glyph: action.glyph
      color: hit.containsMouse && action.enabled ? Colors.text : Tokens.on_surface_variant
    }
    LoadingSpinner { visible: action.busy; anchors.centerIn: parent; size: 16; color: Tokens.on_surface_variant }
    MouseArea {
      id: hit
      anchors.fill: parent
      hoverEnabled: true
      enabled: action.enabled
      cursorShape: Qt.PointingHandCursor
      onClicked: action.clicked()
    }
  }

  Column {
    width: parent.width
    spacing: 16

    Item {
      width: parent.width
      height: 32
      PopupHeader { id: header; title: root.title; anchors.verticalCenter: parent.verticalCenter; width: implicitWidth }
      Row {
        anchors { right: parent.right; rightMargin: 36; verticalCenter: parent.verticalCenter }
        spacing: 4
        HeaderAction {
          visible: root.radioEnabled
          iconName: "refresh"
          busy: root.refreshBusy
          enabled: !root.refreshBusy
          anchors.verticalCenter: parent.verticalCenter
          onClicked: root.refreshItems()
        }
        HeaderAction {
          visible: root.radioEnabled
          glyph: "\uf067"
          enabled: root.addEnabled
          anchors.verticalCenter: parent.verticalCenter
          onClicked: root.addRequested()
        }
        ToggleSwitch {
          anchors.verticalCenter: parent.verticalCenter
          checked: root.radioEnabled
          enabled: root.toggleEnabled
          onToggled: root.toggleRequested()
        }
      }
    }

    // Offline placeholder
    Column {
      visible: !root.radioEnabled
      width: parent.width
      spacing: 12
      topPadding: 40
      R1Icon { anchors.horizontalCenter: parent.horizontalCenter; iconName: root.offlineIcon; font.pixelSize: Tokens.textHeading; color: Tokens.on_surface_variant }
      Label { width: parent.width; text: root.offlineTitle; role: "caption"; horizontalAlignment: Text.AlignHCenter }
    }

    // Loading skeleton
    Column {
      visible: root.radioEnabled && root.loading
      width: parent.width
      spacing: 8
      Repeater {
        model: 3
        Rectangle {
          width: parent.width; height: 52; radius: 12; color: Colors.surface_alt
          Rectangle { x: 52; y: 15; width: parent.width - 152; height: 8; radius: 4; color: Colors.outline_variant }
          Rectangle { x: 52; y: 31; width: parent.width - 224; height: 6; radius: 3; color: Colors.outline_variant }
        }
      }
    }

    ScrollList {
      visible: root.radioEnabled && !root.loading
      maxHeight: root.listMaxHeight
      Repeater { model: root.model; delegate: root.rowDelegate }
      Label { visible: root.model.length === 0; text: root.emptyText; role: "hint" }
    }

    Label { visible: root.errorText !== ""; width: parent.width; text: root.errorText; role: "error" }
  }
}
