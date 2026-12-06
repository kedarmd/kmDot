import QtQuick
import qs
import "../components"

// Shared shell for the Wi-Fi and Bluetooth dropdowns: header, master switch,
// offline / loading / list states, error line. Concrete radios supply only
// their data (model, rowDelegate) and wording.
PopupBase {
  id: root
  cardRadius: 20
  cardBorderWidth: 1
  cardBorderColor: Colors.outline_variant
  cardMinHeight: !root.radioEnabled || root.loading ? 400 : 0
  escapeCloses: true

  // ---- adapter contract ----
  property alias headerIcon: header.icon
  property bool radioEnabled: false
  property bool toggleEnabled: true
  property string statusTitle: ""
  property string statusSubtitle: ""
  property string sectionLabel: ""
  property var model: []
  property Component rowDelegate: null
  property string emptyText: ""
  property bool loading: false
  property string loadingText: ""
  property string offlineIcon: ""
  property string offlineTitle: "A moment offline."
  property string offlineText: ""
  property string errorText: ""
  property real listMaxHeight: 232
  signal toggleRequested()

  Column {
    width: parent.width
    spacing: 12

    PopupHeader { id: header; title: root.title }

    SettingToggleRow {
      title: root.statusTitle
      subtitle: root.statusSubtitle
      checked: root.radioEnabled
      toggleEnabled: root.toggleEnabled
      onToggled: root.toggleRequested()
    }

    // Offline placeholder
    Column {
      visible: !root.radioEnabled
      width: parent.width
      spacing: 16
      topPadding: 32
      R1Icon { anchors.horizontalCenter: parent.horizontalCenter; iconName: root.offlineIcon; font.pixelSize: Tokens.textHeading }
      Label { width: parent.width; text: root.offlineTitle; role: "title"; horizontalAlignment: Text.AlignHCenter }
      Label { width: parent.width; text: root.offlineText; role: "caption"; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap }
    }

    // Loading skeleton
    Column {
      visible: root.radioEnabled && root.loading
      width: parent.width
      spacing: 16
      Repeater {
        model: 2
        Rectangle {
          width: parent.width; height: 64; radius: 16; color: Colors.surface_alt
          Rectangle { x: 64; y: 16; width: parent.width - 152; height: 8; color: Colors.outline_variant }
          Rectangle { x: 64; y: 36; width: parent.width - 224; height: 8; color: Colors.outline_variant }
        }
      }
      Label { text: root.loadingText; role: "caption" }
    }

    Label { visible: root.radioEnabled && !root.loading; text: root.sectionLabel; role: "section" }

    ScrollList {
      visible: root.radioEnabled && !root.loading
      maxHeight: root.listMaxHeight
      Repeater { model: root.model; delegate: root.rowDelegate }
      Label { visible: root.model.length === 0; text: root.emptyText; role: "hint" }
    }

    Label { visible: root.errorText !== ""; width: parent.width; text: root.errorText; role: "error" }
  }
}
