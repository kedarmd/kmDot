import QtQuick
import Quickshell
import qs
import "../components"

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

  function logicalWidth(display) { return display.width / (display.scale || 1) }
  function logicalHeight(display) { return display.height / (display.scale || 1) }
  function visualPosition(display) {
    if (DisplayState.currentMode !== "mirror") return { x: display.x, y: display.y }
    let x = 0
    const ordered = root.displays.slice().sort((a, b) => a.name.localeCompare(b.name))
    for (const item of ordered) {
      if (item.name === display.name) return { x: x, y: 0 }
      x += root.logicalWidth(item) + 48
    }
    return { x: x, y: 0 }
  }
  function bounds() {
    if (!root.displays.length) return { minX: 0, minY: 0, width: 1, height: 1 }
    const first = root.visualPosition(root.displays[0])
    let minX = first.x, minY = first.y
    let maxX = minX, maxY = minY
    for (const display of root.displays) {
      const pos = root.visualPosition(display)
      minX = Math.min(minX, pos.x)
      minY = Math.min(minY, pos.y)
      maxX = Math.max(maxX, pos.x + root.logicalWidth(display))
      maxY = Math.max(maxY, pos.y + root.logicalHeight(display))
    }
    return { minX: minX, minY: minY, width: Math.max(1, maxX - minX), height: Math.max(1, maxY - minY) }
  }
  function mapScale() {
    const b = root.bounds()
    return Math.min(Math.max(1, layoutCanvas.width - 24) / b.width,
                    Math.max(1, layoutCanvas.height - 24) / b.height)
  }
  function mapX(display) {
    const b = root.bounds(), factor = root.mapScale()
    return (layoutCanvas.width - b.width * factor) / 2 + (root.visualPosition(display).x - b.minX) * factor
  }
  function mapY(display) {
    const b = root.bounds(), factor = root.mapScale()
    return (layoutCanvas.height - b.height * factor) / 2 + (root.visualPosition(display).y - b.minY) * factor
  }
  function tileWidth(display) { return root.logicalWidth(display) * root.mapScale() }
  function tileHeight(display) { return root.logicalHeight(display) * root.mapScale() }

  function commitDrop(name, visualX, visualY) {
    const moving = root.displays.find(display => display.name === name)
    if (!moving || !root.canArrange) return
    let target = null, nearest = Number.MAX_VALUE
    const movingCenterX = visualX + root.tileWidth(moving) / 2
    const movingCenterY = visualY + root.tileHeight(moving) / 2
    for (const display of root.displays) {
      if (display.name === name) continue
      const dx = movingCenterX - (root.mapX(display) + root.tileWidth(display) / 2)
      const dy = movingCenterY - (root.mapY(display) + root.tileHeight(display) / 2)
      const distance = dx * dx + dy * dy
      if (distance < nearest) { nearest = distance; target = display }
    }
    if (!target) return

    const b = root.bounds(), factor = root.mapScale()
    const originX = (layoutCanvas.width - b.width * factor) / 2 - b.minX * factor
    const originY = (layoutCanvas.height - b.height * factor) / 2 - b.minY * factor
    const logicalX = (visualX - originX) / factor
    const logicalY = (visualY - originY) / factor
    const dx = movingCenterX - (root.mapX(target) + root.tileWidth(target) / 2)
    const dy = movingCenterY - (root.mapY(target) + root.tileHeight(target) / 2)

    let x, y
    if (Math.abs(dx) >= Math.abs(dy)) {
      x = dx >= 0 ? target.x + root.logicalWidth(target) : target.x - root.logicalWidth(moving)
      y = Math.round(logicalY)
    } else {
      x = Math.round(logicalX)
      y = dy >= 0 ? target.y + root.logicalHeight(target) : target.y - root.logicalHeight(moving)
    }
    DisplayState.setDisplayPosition(name, x, y)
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

    Row {
      width: parent.width
      height: 32
      spacing: 12
      R1Icon {
        width: 24; height: 24; anchors.verticalCenter: parent.verticalCenter
        iconName: "display"; font.pixelSize: Tokens.textTitle; color: Colors.text
      }
      Label {
        id: displayTitle
        anchors.verticalCenter: parent.verticalCenter
        text: "Display"; font.pixelSize: Tokens.textTitle
        font.weight: Font.DemiBold; 
      }
      Item { width: Math.max(0, parent.width - 36 - displayTitle.implicitWidth - 70); height: 1 }
      Label {
        id: applyLabel
        width: 70; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter
        text: DisplayState.changeBusy ? "Applying…" : ""
        font.pixelSize: Tokens.textCaption; color: Colors.primary
      }
    }

    Column {
      width: parent.width
      spacing: 8
      Row {
        width: parent.width; height: 18
        Label { id: layoutLabel; text: "DISPLAY LAYOUT"; font.pixelSize: Tokens.textCaption; color: Colors.text_alt }
        Item { width: Math.max(0, parent.width - layoutLabel.implicitWidth - 180); height: 1 }
        Label {
          id: dragHint
          width: 180; horizontalAlignment: Text.AlignRight
        text: root.canArrange ? "Drag a screen to reposition" : DisplayState.currentMode === "mirror" ? "Mirrored · arrange in Extend" : root.displays.length > 1 ? "Switch to Extend to arrange" : ""
          font.pixelSize: Tokens.textCaption; color: Tokens.mutedText
        }
      }
      Rectangle {
        width: parent.width; height: 200; radius: 24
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
              readonly property real normalX: root.mapX(modelData)
              readonly property real normalY: root.mapY(modelData)
              readonly property bool selected: index === DisplayState.selectedIdx

              x: dragging ? previewX : normalX
              y: dragging ? previewY : normalY
              width: root.tileWidth(modelData)
              height: root.tileHeight(modelData)
              radius: 12
              color: selected ? Colors.primary_container : Colors.surface
              border.width: dragging ? 2 : selected ? 2 : 0
              border.color: dragging || selected ? Colors.focus : Colors.outline_variant
              opacity: modelData.disabled ? 0.5 : 1
              z: dragging ? 5 : index === DisplayState.selectedIdx ? 2 : 1

              Column {
                anchors.centerIn: parent
                width: Math.max(1, parent.width - 12)
                spacing: 3
                Label {
                  width: parent.width; horizontalAlignment: Text.AlignHCenter
                  text: String(index + 1); font.pixelSize: Tokens.textTitle
                  color: screenTile.selected ? Colors.on_primary_container : Colors.text
                }
                Label {
                  width: parent.width; horizontalAlignment: Text.AlignHCenter
                  text: modelData.name; elide: Text.ElideRight
                  font.pixelSize: Tokens.textCaption
                  color: screenTile.selected ? Colors.on_primary_container : Colors.text_alt
                }
                Label {
                  visible: screenTile.height > 56
                  width: parent.width; horizontalAlignment: Text.AlignHCenter
                  text: modelData.width + " × " + modelData.height
                  font.pixelSize: Tokens.textCaption
                  color: screenTile.selected ? Colors.on_primary_container : Tokens.mutedText
                }
              }

              TapHandler { onTapped: DisplayState.selectDisplay(index) }
              DragHandler {
                id: screenDrag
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
            text: "No displays detected"; color: Colors.text_alt
          }
        }
      }
    }

    Column {
      width: parent.width; spacing: 4
      Row {
        width: parent.width
        Label {
          id: selectedNameLabel
          width: parent.width - 70
          text: !root.selectedDisplay ? "No display selected"
            : /^(eDP|LVDS|DSI)/i.test(root.selectedDisplay.name) ? "Built-in display · " + root.selectedDisplay.name : root.selectedDisplay.name
          font.pixelSize: Tokens.textSubtitle; font.weight: Font.DemiBold
          elide: Text.ElideRight
        }
        Item { width: Math.max(0, parent.width - selectedNameLabel.width - 70); height: 1 }
        Label {
          id: displayStatus
          width: 70; horizontalAlignment: Text.AlignRight
          text: root.selectedDisplay ? (root.selectedDisplay.disabled ? "Disabled" : root.selectedDisplay.focused ? "This display" : "") : ""
          font.pixelSize: Tokens.textCaption
          color: root.selectedDisplay && root.selectedDisplay.disabled ? Tokens.mutedText : Colors.primary
        }
      }
      Label {
        text: root.selectedDisplay ? root.selectedDisplay.width + " × " + root.selectedDisplay.height + " · " + root.selectedDisplay.refresh.toFixed(2) + " Hz" : ""
        font.pixelSize: Tokens.textCaption; color: Colors.text_alt
      }
    }

    Column {
      id: resolutionSection
      width: parent.width; spacing: 8
      z: root.resolutionOpen ? 10 : 0
      Label { text: "RESOLUTION · REFRESH RATE"; font.pixelSize: Tokens.textCaption; color: Colors.text_alt }
      Item {
        id: resolutionControl
        width: parent.width
        height: 34
        Rectangle {
          anchors.fill: parent
          radius: 8; color: Colors.surface_alt
          border.width: 1; border.color: root.resolutionOpen ? Colors.focus : Colors.outline_variant
          Label {
            anchors.left: parent.left; anchors.leftMargin: 14; anchors.verticalCenter: parent.verticalCenter
            text: root.selectedDisplay ? root.selectedDisplay.width + " × " + root.selectedDisplay.height : "No display selected"
          }
          Label {
            anchors.right: parent.right; anchors.rightMargin: 40; anchors.verticalCenter: parent.verticalCenter
            text: root.selectedDisplay ? root.selectedDisplay.refresh.toFixed(2) + " Hz" : ""
            color: Colors.text_alt
          }
          R1Icon {
            anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
            glyph: "\uf078"; rotation: root.resolutionOpen ? 180 : 0
            font.family: Tokens.fontGlyph; font.pixelSize: Tokens.textBody; color: Colors.text_alt
            Behavior on rotation { NumberAnimation { duration: Tokens.motionFast; easing.type: Tokens.motionEasing } }
          }
          MouseArea { anchors.fill: parent; enabled: !!root.selectedDisplay && !DisplayState.changeBusy; onClicked: root.resolutionOpen = !root.resolutionOpen }
        }
        Rectangle {
          y: parent.height + 6
          width: parent.width; height: root.resolutionOpen ? Math.min(resolutionList.contentHeight + 12, 180) : 0
          visible: root.resolutionOpen; radius: 12; color: Colors.surface_high; border.width: 1; border.color: Colors.outline_variant; clip: true
          ListView {
            id: resolutionList
            anchors.fill: parent; anchors.margins: 6; clip: true
            model: root.selectedDisplay ? root.selectedDisplay.modes : []
            delegate: Item {
              required property var modelData
              required property int index
              width: resolutionList.width; height: 34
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
                anchors.left: parent.left; anchors.leftMargin: 12; anchors.verticalCenter: parent.verticalCenter
                text: modelData.width + " × " + modelData.height
                color: parent.chosen ? Colors.text : Colors.text_alt
              }
              Label {
                anchors.right: parent.right; anchors.rightMargin: parent.chosen ? 34 : 12; anchors.verticalCenter: parent.verticalCenter
                text: modelData.refresh.toFixed(2) + " Hz"
                color: parent.chosen ? Colors.text : Colors.text_alt
              }
              R1Icon {
                anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                visible: parent.chosen; glyph: "\uf00c"
                font.family: Tokens.fontGlyph; font.pixelSize: Tokens.textCaption; color: Colors.primary
              }
              MouseArea {
                id: modeMouse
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

    Column {
      width: parent.width; spacing: 8
      Row {
        width: parent.width
        Label { id: brightnessLabel; text: "BRIGHTNESS"; font.pixelSize: Tokens.textCaption; color: Colors.text_alt }
        Item { width: Math.max(0, parent.width - brightnessLabel.implicitWidth - 90); height: 1 }
        Label {
          id: brightnessValue
          width: 90; horizontalAlignment: Text.AlignRight
          text: root.selectedDisplay && DisplayState.selectedHasBacklight ? DisplayState.percentFor(DisplayState.selectedDevice) + "%" : "Unavailable"
          color: root.selectedDisplay && DisplayState.selectedHasBacklight ? Colors.primary : Tokens.mutedText
        }
      }
      SliderBar {
        width: parent.width; height: 40; trackHeight: 8; barRadius: 4
        enabled: root.selectedDisplay && DisplayState.selectedHasBacklight
        thumbVisible: enabled; thumbSize: 16
        opacity: enabled ? 1 : 0.38
        value: DisplayState.curFor(DisplayState.selectedDevice) / DisplayState.maxFor(DisplayState.selectedDevice)
        trackColor: Colors.surface_alt; fillColor: Colors.primary
        thumbColor: Colors.surface_high; thumbBorderColor: Colors.primary
        onChanged: value => DisplayState.applyBrightness(DisplayState.selectedDevice,
          Math.round(value * DisplayState.maxFor(DisplayState.selectedDevice)))
      }
    }

    PillButton {
      width: parent.width; height: 34; filled: true
      text: "Color adjustment"; glyph: "\uf1de"
      enabled: !!root.selectedDisplay
      onClicked: { root.colorOpen = true; root.resolutionOpen = false; DisplayColorState.refresh() }
    }

    Column {
      width: parent.width; spacing: 8
      Label { text: "SCALE"; font.pixelSize: Tokens.textCaption; color: Colors.text_alt }
      Row {
        width: parent.width; spacing: 8
        Repeater {
          model: [1, 1.25, 1.5, 2]
          PillButton {
            required property var modelData
            buttonStyle: "action"
            width: (parent.width - 24) / 4; height: 34; filled: true
            inactiveFillColor: Colors.surface_alt
            active: root.selectedDisplay && root.selectedDisplay.scale === modelData
            enabled: !!root.selectedDisplay && !DisplayState.changeBusy
            text: Math.round(modelData * 100) + "%"; textSize: 13
            onClicked: DisplayState.applyScale(DisplayState.selectedName, modelData)
          }
        }
      }
    }

    Column {
      width: parent.width; spacing: 8
      Label { text: "DISPLAY MODE"; font.pixelSize: Tokens.textCaption; color: Colors.text_alt }
      Row {
        width: parent.width; spacing: 8
        Repeater {
          model: [{ label: "Extend", value: "extend" }, { label: "Mirror", value: "mirror" }, { label: "External", value: "external" }]
          PillButton {
            required property var modelData
            buttonStyle: "action"
            width: (parent.width - 16) / 3; height: 34; filled: true
            inactiveFillColor: Colors.surface_alt
            active: DisplayState.currentMode === modelData.value
            enabled: root.displays.length > 0 && !DisplayState.changeBusy
              && (modelData.value === "extend" || root.displays.length > 1)
            text: modelData.label; textSize: 13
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
      visible: DisplayState.changeError !== ""
      width: parent.width; wrapMode: Text.WordWrap
      text: DisplayState.changeError
      font.pixelSize: Tokens.textCaption; color: Tokens.errorText
    }
  }
}
