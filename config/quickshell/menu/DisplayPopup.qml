import QtQuick
import Quickshell
import qs
import "../components"
import "../components/displaygeometry.js" as DisplayGeom

PopupBase {
  id: root

  sockName: "kmdot-display"
  title: "Display"
  cardWidth: 424
  cardChrome: 48
  cardRadius: 20
  cardBorderWidth: 1
  cardBorderColor: Colors.outline_variant

  readonly property var displays: DisplayState.displays
  readonly property var selectedDisplay: DisplayState.selectedDisplay
  readonly property bool canArrange: displays.length > 1
    && DisplayState.currentMode === "extend" && !DisplayState.changeBusy
  property bool colorOpen: false
  property bool resolutionOpen: false
  property int hoveredModeIndex: -1
  property string pendingDisplayMode: ""
  onResolutionOpenChanged: if (!root.resolutionOpen) root.hoveredModeIndex = -1

  Timer {
    id: applyModeTimer
    interval: Tokens.motionStandard + 16
    onTriggered: DisplayState.applyMode(root.pendingDisplayMode)
  }

  function refreshItems() {
    DisplayState.refreshDisplays()
    DisplayState.detectBacklights()
    DisplayColorState.refresh()
  }
  function openedChange() {
    DisplayState.monitorsActive = root.opened
    DisplayColorState.monitoring = root.opened
    if (!root.opened) { root.resolutionOpen = false; root.colorOpen = false }
  }

  function commitDrop(name, visualX, visualY) {
    if (!root.canArrange) return
    const pos = DisplayGeom.commitDropPosition(
      name, visualX, visualY, root.displays, DisplayState.currentMode, layoutCanvas.width, layoutCanvas.height)
    if (pos) DisplayState.setDisplayPosition(name, pos.x, pos.y)
  }

  DisplayColorControls {
    width: parent.width
    visible: root.colorOpen
    onBack: root.colorOpen = false
  }

  Column {
    visible: !root.colorOpen
    width: parent.width
    spacing: 16

    Item {
      width: parent.width
      height: header.implicitHeight
      PopupHeader {
        id: header
        title: "Display"
        icon: R1Icon { iconName: "display"; font.pixelSize: Tokens.textTitle }
      }
      Label {
        anchors { right: parent.right; verticalCenter: header.verticalCenter }
        role: "caption"
        color: Colors.primary
        text: DisplayState.changeBusy ? "Applying…" : ""
      }
    }

    Column {
      width: parent.width
      spacing: 8
      Item {
        width: parent.width
        height: layoutLabel.implicitHeight
        Label { id: layoutLabel; role: "section"; text: "DISPLAY LAYOUT" }
        Label {
          anchors.right: parent.right
          role: "hint"
          text: root.canArrange ? "Drag a screen to reposition"
            : DisplayState.currentMode === "mirror" ? "Mirrored · arrange in Extend"
            : root.displays.length > 1 ? "Switch to Extend to arrange" : ""
        }
      }
      Rectangle {
        width: parent.width; height: 200; radius: 16
        color: Colors.surface_alt
        clip: true
        Item {
          id: layoutCanvas
          anchors.fill: parent; anchors.margins: 12
          clip: true
          Repeater {
            model: root.displays
            delegate: Rectangle {
              id: screenTile
              required property var modelData
              required property int index
              property bool dragging: false
              property real previewX: 0
              property real previewY: 0
              property real dragOriginX: 0
              property real dragOriginY: 0
              readonly property real normalX: DisplayGeom.mapX(modelData, root.displays, DisplayState.currentMode, layoutCanvas.width, layoutCanvas.height)
              readonly property real normalY: DisplayGeom.mapY(modelData, root.displays, DisplayState.currentMode, layoutCanvas.width, layoutCanvas.height)
              readonly property bool selected: index === DisplayState.selectedIdx

              x: dragging ? previewX : normalX
              y: dragging ? previewY : normalY
              width: DisplayGeom.tileWidth(modelData, root.displays, DisplayState.currentMode, layoutCanvas.width, layoutCanvas.height)
              height: DisplayGeom.tileHeight(modelData, root.displays, DisplayState.currentMode, layoutCanvas.width, layoutCanvas.height)
              radius: 12
              color: selected ? Colors.primary_container : Colors.surface
              border.width: dragging || selected ? 2 : 0
              border.color: dragging || selected ? Colors.focus : Colors.outline_variant
              opacity: modelData.disabled ? 0.5 : 1
              z: dragging ? 5 : index === DisplayState.selectedIdx ? 2 : 1

              Column {
                anchors.centerIn: parent
                width: Math.max(1, parent.width - 12)
                spacing: 3
                Label {
                  role: "title"
                  width: parent.width; horizontalAlignment: Text.AlignHCenter
                  text: String(index + 1)
                  color: screenTile.selected ? Colors.on_primary_container : Colors.text
                }
                Label {
                  role: "caption"
                  width: parent.width; horizontalAlignment: Text.AlignHCenter
                  text: modelData.name; elide: Text.ElideRight
                  color: screenTile.selected ? Colors.on_primary_container : Colors.text_alt
                }
                Label {
                  role: "caption"
                  visible: screenTile.height > 56
                  width: parent.width; horizontalAlignment: Text.AlignHCenter
                  text: modelData.width + " × " + modelData.height
                  color: screenTile.selected ? Colors.on_primary_container : Tokens.mutedText
                }
              }

              TapHandler { onTapped: DisplayState.selectDisplay(index) }
              DragHandler {
                target: null
                enabled: root.canArrange
                onActiveChanged: {
                  if (active) {
                    DisplayState.selectDisplay(index)
                    screenTile.previewX = screenTile.x
                    screenTile.previewY = screenTile.y
                    screenTile.dragOriginX = screenTile.x
                    screenTile.dragOriginY = screenTile.y
                    screenTile.dragging = true
                  } else if (screenTile.dragging) {
                    root.commitDrop(modelData.name, screenTile.previewX, screenTile.previewY)
                    screenTile.dragging = false
                  }
                }
                onTranslationChanged: if (active) {
                  screenTile.previewX = screenTile.dragOriginX + translation.x
                  screenTile.previewY = screenTile.dragOriginY + translation.y
                }
              }
            }
          }
          Label {
            anchors.centerIn: parent
            visible: root.displays.length === 0
            text: "No displays detected"; role: "caption"
          }
        }
      }
    }

    Column {
      width: parent.width; spacing: 4
      Item {
        width: parent.width
        height: selectedNameLabel.implicitHeight
        Label {
          id: selectedNameLabel
          role: "subtitle"
          width: parent.width - 78
          text: !root.selectedDisplay ? "No display selected"
            : /^(eDP|LVDS|DSI)/i.test(root.selectedDisplay.name) ? "Built-in display · " + root.selectedDisplay.name : root.selectedDisplay.name
          elide: Text.ElideRight
        }
        Label {
          anchors { right: parent.right; verticalCenter: selectedNameLabel.verticalCenter }
          role: "caption"
          text: root.selectedDisplay ? (root.selectedDisplay.disabled ? "Disabled" : root.selectedDisplay.focused ? "This display" : "") : ""
          color: root.selectedDisplay && root.selectedDisplay.disabled ? Tokens.mutedText : Colors.primary
        }
      }
      Label {
        role: "caption"
        text: root.selectedDisplay ? root.selectedDisplay.width + " × " + root.selectedDisplay.height + " · " + root.selectedDisplay.refresh.toFixed(2) + " Hz" : ""
      }
    }

    Column {
      width: parent.width; spacing: 8
      z: root.resolutionOpen ? 10 : 0
      Label { role: "section"; text: "RESOLUTION · REFRESH RATE" }
      Item {
        width: parent.width
        height: 34
        Rectangle {
          anchors.fill: parent
          radius: 8; color: Colors.surface_alt
          border.width: 1; border.color: root.resolutionOpen ? Colors.focus : Colors.outline_variant
          Label {
            anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
            text: root.selectedDisplay ? root.selectedDisplay.width + " × " + root.selectedDisplay.height : "No display selected"
          }
          Label {
            anchors { right: parent.right; rightMargin: 40; verticalCenter: parent.verticalCenter }
            text: root.selectedDisplay ? root.selectedDisplay.refresh.toFixed(2) + " Hz" : ""
            color: Colors.text_alt
          }
          R1Icon {
            anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
            glyph: "\uf078"; rotation: root.resolutionOpen ? 180 : 0
            font.pixelSize: Tokens.textBody; color: Colors.text_alt
            Behavior on rotation { NumberAnimation { duration: Tokens.motionFast; easing.type: Tokens.motionEasing } }
          }
          MouseArea { anchors.fill: parent; enabled: !!root.selectedDisplay && !DisplayState.changeBusy; onClicked: root.resolutionOpen = !root.resolutionOpen }
        }
        Rectangle {
          y: parent.height + 6
          width: parent.width
          height: root.resolutionOpen ? Math.min(resolutionScroll.height + 12, 180) : 0
          visible: root.resolutionOpen; radius: 12; color: Colors.surface_high
          border.width: 1; border.color: Colors.outline_variant; clip: true
          ScrollList {
            id: resolutionScroll
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 6 }
            maxHeight: 168; minHeight: 34; spacing: 0
            Repeater {
              model: root.selectedDisplay ? root.selectedDisplay.modes : []
              delegate: Item {
                required property var modelData
                required property int index
                width: parent.width; height: 34
                readonly property bool hovered: root.hoveredModeIndex === index
                readonly property bool chosen: root.selectedDisplay
                  && root.selectedDisplay.width === modelData.width
                  && root.selectedDisplay.height === modelData.height
                  && Math.abs(root.selectedDisplay.refresh - modelData.refresh) < 0.02
                Rectangle {
                  anchors.fill: parent; radius: 8
                  color: parent.hovered || (parent.chosen && root.hoveredModeIndex < 0) ? Colors.surface_alt : "transparent"
                }
                Label {
                  anchors { left: parent.left; leftMargin: 12; verticalCenter: parent.verticalCenter }
                  text: modelData.width + " × " + modelData.height
                  color: parent.chosen ? Colors.text : Colors.text_alt
                }
                Label {
                  anchors { right: parent.right; rightMargin: parent.chosen ? 34 : 12; verticalCenter: parent.verticalCenter }
                  text: modelData.refresh.toFixed(2) + " Hz"
                  color: parent.chosen ? Colors.text : Colors.text_alt
                }
                R1Icon {
                  anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                  visible: parent.chosen; glyph: "\uf00c"
                  font.pixelSize: Tokens.textCaption; color: Colors.primary
                }
                MouseArea {
                  anchors.fill: parent; enabled: !DisplayState.changeBusy
                  hoverEnabled: true
                  cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                  onEntered: root.hoveredModeIndex = index
                  onExited: if (root.hoveredModeIndex === index) root.hoveredModeIndex = -1
                  onClicked: { DisplayState.applyDisplayMode(modelData); root.resolutionOpen = false }
                }
              }
            }
          }
        }
      }
    }

    Column {
      width: parent.width; spacing: 8
      Item {
        width: parent.width; height: brightnessLabel.implicitHeight
        Label { id: brightnessLabel; role: "section"; text: "BRIGHTNESS" }
        Label {
          anchors.right: parent.right
          role: "caption"
          text: root.selectedDisplay && DisplayState.selectedHasBacklight ? DisplayState.percentFor(DisplayState.selectedDevice) + "%" : "Unavailable"
          color: root.selectedDisplay && DisplayState.selectedHasBacklight ? Colors.primary : Tokens.mutedText
        }
      }
      ThumbSlider {
        enabled: root.selectedDisplay && DisplayState.selectedHasBacklight
        opacity: enabled ? 1 : 0.38
        value: DisplayState.curFor(DisplayState.selectedDevice) / DisplayState.maxFor(DisplayState.selectedDevice)
        onChanged: value => DisplayState.applyBrightness(DisplayState.selectedDevice,
          Math.round(value * DisplayState.maxFor(DisplayState.selectedDevice)))
      }
    }

    PillButton {
      width: parent.width; filled: true
      text: "Color adjustment"; glyph: "\uf1de"
      enabled: !!root.selectedDisplay
      onClicked: { root.colorOpen = true; root.resolutionOpen = false; DisplayColorState.refresh() }
    }

    Column {
      width: parent.width; spacing: 8
      Label { role: "section"; text: "SCALE" }
      Row {
        width: parent.width; spacing: 8
        Repeater {
          model: [1, 1.25, 1.5, 2]
          PillButton {
            required property var modelData
            width: (parent.width - 24) / 4; filled: true
            active: root.selectedDisplay && root.selectedDisplay.scale === modelData
            enabled: !!root.selectedDisplay && !DisplayState.changeBusy
            text: Math.round(modelData * 100) + "%"
            onClicked: DisplayState.applyScale(DisplayState.selectedName, modelData)
          }
        }
      }
    }

    Column {
      width: parent.width; spacing: 8
      Label { role: "section"; text: "DISPLAY MODE" }
      Row {
        width: parent.width; spacing: 8
        Repeater {
          model: [{ label: "Extend", value: "extend" }, { label: "Mirror", value: "mirror" }, { label: "External", value: "external" }]
          PillButton {
            required property var modelData
            width: (parent.width - 16) / 3; filled: true
            active: DisplayState.currentMode === modelData.value
            enabled: root.displays.length > 0 && !DisplayState.changeBusy
              && (modelData.value === "extend" || root.displays.length > 1)
            text: modelData.label
            onClicked: {
              if (modelData.value === DisplayState.currentMode) return
              // Release the fullscreen input grab before its screen becomes
              // mirrored or disabled. Reopen from the surviving bar afterward.
              root.pendingDisplayMode = modelData.value
              root.close()
              applyModeTimer.restart()
            }
          }
        }
      }
    }

    Label {
      role: "error"
      visible: DisplayState.changeError !== ""
      width: parent.width; wrapMode: Text.WordWrap
      text: DisplayState.changeError
    }
  }
}
