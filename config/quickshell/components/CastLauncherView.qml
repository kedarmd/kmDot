import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import "../launcher/plugin/ui" as Cast
import "../launcher/plugin/compat" as CastCompat
import "./popuppos.js" as Pos

// Opt-in presentation for LauncherBase. Search, selection and activation remain
// in the existing controller; no desktop commands are owned by this view.
PanelWindow {
  id: view
  required property var controller
  readonly property string uiFont: CastCompat.Style.font.menuFamily
  readonly property bool hasHeaderAction: !controller.detailMode && (controller.listStatusActionText !== ""
    || (controller.footerActionVisible && controller.footerActionText !== "")
    )
  readonly property bool hasHeaderMenu: controller.headerActionOptions.length > 0
  property int headerMenuSelectedIndex: 0
  property alias inputItem: searchInput
  property alias listItem: resultsList
  property alias navItem: navKeys

  function openHeaderMenu() {
    const options = view.controller.headerActionOptions
    const selected = options.findIndex(option => option.id === view.controller.headerActionValue)
    view.headerMenuSelectedIndex = Math.max(0, selected)
    view.controller.headerMenuOpen = !view.controller.headerMenuOpen
  }

  function moveHeaderMenu(delta) {
    const length = view.controller.headerActionOptions.length
    if (length > 0) view.headerMenuSelectedIndex = (view.headerMenuSelectedIndex + delta + length) % length
  }

  function chooseHeaderMenu(index) {
    const option = view.controller.headerActionOptions[index]
    if (!option) return
    view.controller.headerMenuOpen = false
    view.controller.headerActionSelected(option.id)
  }

  visible: controller.presentationVisible
  screen: Pos.focusedWorkspaceScreen(Quickshell.screens, Hyprland.monitorFor,
    Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.monitor : Hyprland.focusedMonitor)
  anchors { top: true; bottom: true; left: true; right: true }
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: controller.sockName
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

  Connections {
    target: view.controller
    function onOpenedChanged() { if (!view.controller.opened) view.controller.headerMenuOpen = false }
  }

  Rectangle {
    z: 0
    anchors.fill: parent
    color: Colors.scrim
    opacity: view.controller.opened ? 0.3 : 0
    Behavior on opacity { NumberAnimation { duration: Tokens.motionStandard; easing.type: Tokens.motionEasing } }
  }
  MouseArea {
    z: 1
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton
    onPressed: view.controller.closeLauncher()
  }

  Rectangle {
    id: card
    z: 2
    objectName: "castLauncherCard"
    anchors.centerIn: parent
    width: Math.min(view.controller.cardWidth, parent.width - 32)
    height: Math.min(view.controller.cardHeight, parent.height - 32)
    radius: 20
    color: Colors.surface
    border.width: 1
    border.color: Colors.outline_variant
    opacity: view.controller.opened ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Tokens.motionStandard; easing.type: Tokens.motionEasing } }
    layer.enabled: true
    layer.effect: MultiEffect {
      shadowEnabled: true
      shadowColor: "#50000000"
      shadowBlur: 0.6
      shadowVerticalOffset: 8
    }
    MouseArea { anchors.fill: parent }

    Item {
      id: header
      objectName: "castLauncherHeader"
      anchors { top: parent.top; left: parent.left; right: parent.right; margins: 1 }
      height: 64

      Cast.BrandMark {
        width: 26
        height: 26
        anchors { left: parent.left; leftMargin: 19; verticalCenter: parent.verticalCenter }
      }

      TextInput {
        id: searchInput
        objectName: "castLauncherSearch"
        anchors {
          left: parent.left; right: escapeButton.left; verticalCenter: parent.verticalCenter
          leftMargin: 56; rightMargin: 14
        }
        visible: view.controller.searchEnabled && !view.controller.detailMode
        Keys.priority: Keys.BeforeItem
        font.family: view.uiFont
        font.pixelSize: 17
        color: Colors.text
        selectionColor: Colors.text_selection
        selectedTextColor: Colors.on_text_selection
        selectByMouse: true
        clip: true
        echoMode: view.controller.promptMode && view.controller.promptPassword ? TextInput.Password : TextInput.Normal
        cursorDelegate: Rectangle { width: 2; height: searchInput.cursorRectangle.height; color: Colors.primary }

        Text {
          anchors.fill: parent
          visible: searchInput.text === ""
          text: view.controller.promptMode ? "Enter password…"
            : (view.controller.searchPlaceholder || view.controller.title)
          font: searchInput.font
          color: Colors.text
          opacity: 0.55
          elide: Text.ElideRight
        }
        onTextEdited: if (!view.controller.promptMode) view.controller.query = text
        onAccepted: {
          if (view.controller.headerMenuOpen) view.chooseHeaderMenu(view.headerMenuSelectedIndex)
          else if (view.controller.detailMode) view.controller.detailAcceptRequested()
          else if (view.controller.promptMode) {
            const value = text
            view.controller.exitPrompt()
            view.controller.promptSubmitted(value)
          } else view.controller.activate()
        }
        Keys.onDownPressed: function(event) {
          if (view.controller.headerMenuOpen) view.moveHeaderMenu(1)
          else if (view.controller.searchNavigationHandler && view.controller.searchNavigationHandler(1)) {}
          else view.controller.step(1)
          event.accepted = true
        }
        Keys.onUpPressed: function(event) {
          if (view.controller.headerMenuOpen) view.moveHeaderMenu(-1)
          else if (view.controller.searchNavigationHandler && view.controller.searchNavigationHandler(-1)) {}
          else view.controller.step(-1)
          event.accepted = true
        }
        Keys.onEscapePressed: function(event) {
          if (view.controller.headerMenuOpen) view.controller.headerMenuOpen = false
          else if (view.controller.escapeKeyHandler && view.controller.escapeKeyHandler()) {}
          else if (view.controller.detailMode) view.controller.detailBackRequested()
          else if (view.controller.promptMode) view.controller.exitPrompt()
          else view.controller.closeLauncher()
          event.accepted = true
        }
        Keys.onTabPressed: function(event) {
          if (view.controller.footerActionText !== "" || view.controller.listStatusActionText !== "") view.controller.footerActionClicked()
          event.accepted = true
        }
        Keys.onBacktabPressed: function(event) { event.accepted = true }
        Keys.onPressed: function(event) {
          if (event.key === Qt.Key_Escape) {
            if (view.controller.headerMenuOpen) view.controller.headerMenuOpen = false
            else if (view.controller.escapeKeyHandler && view.controller.escapeKeyHandler()) {}
            else if (view.controller.detailMode) view.controller.detailBackRequested()
            else if (view.controller.promptMode) view.controller.exitPrompt()
            else view.controller.closeLauncher()
            event.accepted = true
            return
          }
          if (view.controller.headerMenuOpen) {
            if (event.key === Qt.Key_Down) view.moveHeaderMenu(1)
            else if (event.key === Qt.Key_Up) view.moveHeaderMenu(-1)
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) view.chooseHeaderMenu(view.headerMenuSelectedIndex)
            else if (event.key === Qt.Key_Escape) view.controller.headerMenuOpen = false
            event.accepted = true
            return
          }
          if (view.controller.searchKeyHandler && view.controller.searchKeyHandler(event)) event.accepted = true
          else if (event.key === Qt.Key_PageUp) { view.controller.step(10); event.accepted = true }
          else if (event.key === Qt.Key_PageDown) { view.controller.step(-10); event.accepted = true }
          else if (view.controller.tryItemAction(event)) event.accepted = true
        }
      }

      Text {
        anchors { left: parent.left; right: escapeButton.left; verticalCenter: parent.verticalCenter; leftMargin: 56; rightMargin: 14 }
        visible: !view.controller.searchEnabled || view.controller.detailMode
        text: view.controller.detailMode ? view.controller.headerTitle : (view.controller.headerText || view.controller.headerTitle || view.controller.title)
        font.family: view.uiFont
        font.pixelSize: 17
        color: Colors.text
        elide: Text.ElideRight
      }
      Item {
        id: escapeButton
        anchors { right: headerMenuButton.visible ? headerMenuButton.left : headerAction.visible ? headerAction.left : parent.right; rightMargin: view.hasHeaderAction ? 8 : 18; verticalCenter: parent.verticalCenter }
        width: escapeHint.implicitWidth
        height: escapeHint.implicitHeight
        Cast.KeyHint {
          id: escapeHint
          keys: "Esc"
          color: Colors.text
          fontFamily: view.uiFont
        }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            if (view.controller.escapeKeyHandler && view.controller.escapeKeyHandler()) {}
            else if (view.controller.detailMode) view.controller.detailBackRequested()
            else if (view.controller.promptMode) view.controller.exitPrompt()
            else view.controller.closeLauncher()
          }
        }
      }
      PillButton {
        id: headerAction
        objectName: "castLauncherHeaderAction"
        anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
        visible: view.hasHeaderAction && !view.hasHeaderMenu
        height: 32
        radius: 8
        text: view.controller.listStatusActionText || view.controller.footerActionText
        glyph: view.controller.footerActionGlyph
        fontFamily: view.uiFont
        textSize: 13
        active: view.controller.footerActionActive
        filled: true
        fillColor: Colors.button
        activeTextColor: Colors.on_button
        onClicked: view.controller.footerActionClicked()
      }
      Rectangle {
        id: headerMenuButton
        objectName: "castLauncherHeaderMenuButton"
        anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
        visible: view.hasHeaderAction && view.hasHeaderMenu
        width: menuButtonRow.implicitWidth + 20
        height: 32
        radius: 8
        color: view.controller.headerMenuOpen ? Colors.surface_high : Colors.surface_alt
        border.width: 1
        border.color: Colors.outline_variant
        z: view.controller.headerMenuOpen ? 6 : 0
        Row {
          id: menuButtonRow
          anchors.centerIn: parent
          spacing: 6
          Text {
            anchors.verticalCenter: parent.verticalCenter
            text: view.controller.headerMenuLabel || view.controller.listStatusActionText || view.controller.footerActionText
            textFormat: Text.PlainText
            font.family: view.uiFont
            font.pixelSize: 13
            color: view.controller.headerMenuOpen ? Colors.text : Colors.text_alt
          }
          R1Icon {
            anchors.verticalCenter: parent.verticalCenter
            iconName: "chevron"
            rotation: 90
            font.pixelSize: 14
            color: Colors.text_alt
          }
        }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: view.openHeaderMenu()
        }
      }
      Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; color: Colors.divider; opacity: 0.6 }
    }

    Item {
      id: navKeys
      anchors.fill: parent
      visible: !view.controller.searchEnabled
      Keys.priority: Keys.BeforeItem
      Keys.onPressed: function(event) {
        if (view.controller.headerMenuOpen) {
          if (event.key === Qt.Key_Down) view.moveHeaderMenu(1)
          else if (event.key === Qt.Key_Up) view.moveHeaderMenu(-1)
          else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) view.chooseHeaderMenu(view.headerMenuSelectedIndex)
          else if (event.key === Qt.Key_Escape) view.controller.headerMenuOpen = false
          event.accepted = true
        }
        else if (event.key === Qt.Key_Down) { view.controller.step(1); event.accepted = true }
        else if (event.key === Qt.Key_Up) { view.controller.step(-1); event.accepted = true }
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
          if (view.controller.detailMode) view.controller.detailAcceptRequested()
          else view.controller.activate()
          event.accepted = true
        }
        else if (event.key === Qt.Key_Escape) {
          if (view.controller.escapeKeyHandler && view.controller.escapeKeyHandler()) {}
          else if (view.controller.detailMode) view.controller.detailBackRequested()
          else view.controller.closeLauncher()
          event.accepted = true
        }
        else if (event.key === Qt.Key_Tab) {
          if (view.controller.footerActionText !== "" || view.controller.listStatusActionText !== "") view.controller.footerActionClicked()
          event.accepted = true
        }
        else if (view.controller.tryNavItemAction(event)) event.accepted = true
      }
    }

    MouseArea {
      anchors.fill: parent
      visible: view.controller.headerMenuOpen
      z: 5
      onClicked: view.controller.headerMenuOpen = false
    }
    Rectangle {
      id: headerMenu
      objectName: "castLauncherHeaderMenu"
      visible: view.controller.headerMenuOpen
      z: 6
      anchors { top: header.bottom; right: parent.right; topMargin: 4; rightMargin: 18 }
      width: 220
      height: Math.min(220, headerMenuList.contentHeight + 12)
      radius: 14
      color: Colors.surface_high
      border.width: 1
      border.color: Colors.outline_variant
      clip: true
      ListView {
        id: headerMenuList
        anchors.fill: parent
        anchors.margins: 6
        clip: true
        model: view.controller.headerActionOptions
        delegate: Rectangle {
          required property var modelData
          required property int index
          width: ListView.view.width
          height: 34
          radius: 8
          color: index === view.headerMenuSelectedIndex ? Colors.surface_highest : "transparent"
          Text {
            anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
            text: modelData.title
            font.family: view.uiFont
            font.pixelSize: 14
            color: Colors.text
          }
          R1Icon {
            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
            visible: modelData.id === view.controller.headerActionValue
            glyph: "\uf00c"
            font.pixelSize: 13
            color: Colors.primary
          }
          MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onEntered: view.headerMenuSelectedIndex = index
            onClicked: view.chooseHeaderMenu(index)
          }
        }
      }
    }

    Item {
      id: body
      anchors { top: header.bottom; bottom: footer.top; left: parent.left; right: parent.right; leftMargin: 12; rightMargin: 12; topMargin: 12; bottomMargin: listError.visible ? listError.height + 28 : 12 }

      Text {
        id: sectionLabel
        objectName: "castLauncherSection"
        anchors { top: parent.top; left: parent.left; leftMargin: 12 }
        height: visible ? 30 : 0
        visible: false
        verticalAlignment: Text.AlignVCenter
        text: view.controller.headerTitle.toUpperCase()
        font.family: view.uiFont
        font.pixelSize: 11
        font.weight: Font.DemiBold
        font.letterSpacing: 0.7
        color: Colors.text_alt
      }
      Item {
        id: themePreviewPanel
        objectName: "castLauncherThemePreview"
        anchors { top: sectionLabel.bottom; left: parent.left; right: parent.right; topMargin: 2; leftMargin: 10; rightMargin: 10 }
        height: view.controller.themePreview ? 154 : 0
        visible: view.controller.themePreview
        Rectangle {
          anchors.fill: parent
          radius: 14
          color: view.controller.themePreviewColor("base")
          Rectangle {
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 12 }
            height: 16
            radius: 8
            color: view.controller.themePreviewBarColor()
          }
          Rectangle {
            anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 36 }
            width: Math.min(330, parent.width - 32)
            height: 78
            radius: 12
            color: view.controller.themePreviewCardColor()
            Text {
              anchors { left: parent.left; top: parent.top; right: parent.right; leftMargin: 14; rightMargin: 14; topMargin: 10 }
              text: view.controller.selectedItem ? view.controller.itemLabel(view.controller.selectedItem) : "Choose a color theme"
              textFormat: Text.PlainText
              elide: Text.ElideRight
              font.family: view.uiFont
              font.pixelSize: 16
              font.weight: Font.DemiBold
              color: view.controller.themePreviewColor("text")
            }
            Rectangle {
              anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 14; rightMargin: 14; bottomMargin: 10 }
              height: 28
              radius: 8
              color: view.controller.themePreviewColor("primary_container")
              Text {
                anchors.centerIn: parent
                text: "A little calm. A little color."
                font.family: view.uiFont
                font.pixelSize: 11
                color: view.controller.themePreviewColor("on_primary_container")
              }
            }
          }
          Row {
            anchors { left: parent.left; bottom: parent.bottom; leftMargin: 16; bottomMargin: 8 }
            spacing: 8
            Repeater {
              model: ["primary", "primary_alt", "accent", "success", "warning", "error"]
              delegate: Rectangle {
                required property string modelData
                width: 12
                height: 12
                radius: 6
                color: view.controller.themePreviewColor(modelData)
              }
            }
          }
        }
      }
      ListView {
        id: resultsList
        objectName: "castLauncherResults"
        anchors {
          top: view.controller.themePreview ? themePreviewPanel.bottom : sectionLabel.bottom
          left: parent.left; bottom: parent.bottom
          right: previewHost.visible ? previewHost.left : parent.right
          rightMargin: previewHost.visible ? 20 : 10
          topMargin: view.controller.themePreview ? 8 : 0
        }
        clip: true
        visible: !view.controller.promptMode && !view.controller.detailMode && view.controller.bodyContent === null
        model: view.controller.results
        boundsBehavior: Flickable.StopAtBounds
        interactive: true

        CastCompat.PointerMoveGate { id: pointerGate; referenceItem: card }
        Connections {
          target: view.controller
          function onOpenedChanged() { pointerGate.reset() }
          function onQueryChanged() { pointerGate.reset() }
        }

        delegate: Item {
          id: resultRow
          required property var modelData
          required property int index
          readonly property bool selected: view.controller.selectedIndex === index
          readonly property string bodyText: view.controller.itemBody(resultRow.modelData.item)
          readonly property string sectionText: {
            const current = view.controller.itemSection(resultRow.modelData.item)
            if (current === "") return ""
            if (resultRow.index > 0 && view.controller.itemSection(view.controller.results[resultRow.index - 1].item) === current) return ""
            return current
          }
          readonly property real sectionHeight: sectionText === "" ? 0 : 30
          objectName: "castLauncherRow"
          width: ListView.view.width
          height: sectionHeight + (bodyText === "" ? 52 : Math.max(88, rowText.implicitHeight + 20))

          Text {
            visible: resultRow.sectionText !== ""
            anchors { left: parent.left; leftMargin: 12; top: parent.top; topMargin: 4 }
            text: resultRow.sectionText
            font.family: view.uiFont
            font.pixelSize: 11
            font.weight: Font.DemiBold
            color: Colors.text_alt
          }

          Rectangle {
          id: rowBg
          anchors { left: parent.left; right: parent.right; bottom: parent.bottom; top: parent.top; topMargin: resultRow.sectionHeight }
          radius: 12
          color: resultRow.selected ? Colors.surface_high : "transparent"
          border.width: resultRow.selected ? 1 : 0
          border.color: Colors.outline_variant

          Item {
            id: rowLeading
            width: 36
            height: 36
            anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }

            R1Icon {
              id: glyph
              anchors.centerIn: parent
              visible: view.controller.itemIcon(resultRow.modelData.item) === ""
              glyph: view.controller.itemGlyph(resultRow.modelData.item)
              font.pixelSize: 20
              color: resultRow.selected ? Colors.primary : Colors.text_alt
            }
            Image {
              id: rowImage
              objectName: "castLauncherRowImage"
              anchors.fill: parent
              visible: view.controller.itemIcon(resultRow.modelData.item) !== ""
              source: view.controller.itemIcon(resultRow.modelData.item)
              sourceSize: Qt.size(72, 72)
              fillMode: Image.PreserveAspectCrop
              asynchronous: true
              cache: true
              clip: true
            }
          }
          Column {
            id: rowText
            anchors {
              left: rowLeading.right
              right: rowMeta.left
              verticalCenter: resultRow.bodyText === "" ? parent.verticalCenter : undefined
              top: resultRow.bodyText !== "" ? parent.top : undefined
              topMargin: resultRow.bodyText !== "" ? 10 : 0
              leftMargin: 12
              rightMargin: 12
            }
            spacing: 3
            Text {
              width: parent.width
              text: view.controller.itemTitle(resultRow.modelData.item)
              textFormat: Text.PlainText
              font.family: view.uiFont
              font.pixelSize: 15
              font.weight: resultRow.selected ? Font.DemiBold : Font.Medium
              color: Colors.text
              elide: Text.ElideRight
            }
            Text {
              id: rowSubtitle
              width: parent.width
              visible: text !== ""
              text: view.controller.itemSubtitleLive(resultRow.modelData.item)
              textFormat: Text.PlainText
              font.family: view.uiFont
              font.pixelSize: 12
              color: Colors.text_alt
              elide: Text.ElideRight
            }
            Text {
              id: rowBody
              width: parent.width
              visible: resultRow.bodyText !== ""
              text: resultRow.bodyText
              textFormat: Text.PlainText
              font.family: view.uiFont
              font.pixelSize: 12
              color: Colors.text_alt
              wrapMode: Text.Wrap
            }
          }
          Item {
            id: rowMeta
            anchors { right: rowStatus.left; rightMargin: rowStatus.width > 0 ? 8 : 16; verticalCenter: parent.verticalCenter }
            width: view.controller.metaAsKeys ? shortcutKeys.implicitWidth : metaText.implicitWidth
            height: view.controller.metaAsKeys ? shortcutKeys.implicitHeight : metaText.implicitHeight
            Text {
              id: metaText
              visible: !view.controller.metaAsKeys
              text: view.controller.itemMeta(resultRow.modelData.item)
              font.family: view.uiFont
              font.pixelSize: 12
              color: Colors.text_alt
            }
            Cast.KeyHint {
              id: shortcutKeys
              objectName: "castLauncherShortcutKeys"
              visible: view.controller.metaAsKeys
              keys: view.controller.itemMeta(resultRow.modelData.item)
              fontFamily: view.uiFont
              color: Colors.text
            }
          }
          Item {
            id: rowStatus
            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            width: view.controller.itemStatusGlyph(resultRow.modelData.item) === "" ? 0 : 18
            height: 18
            LoadingSpinner {
              anchors.centerIn: parent
              visible: parent.width > 0
              color: Colors.primary
              size: 16
              running: rowStatus.width > 0 && view.controller.itemStatusGlyph(resultRow.modelData.item) === "\uf110"
            }
          }
          Rectangle {
            visible: view.controller.itemProgress(resultRow.modelData.item) > 0
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 10; rightMargin: 10 }
            height: 2
            radius: 1
            color: "transparent"
            Rectangle {
              width: parent.width * Math.max(0, Math.min(1, view.controller.itemProgress(resultRow.modelData.item)))
              height: parent.height
              radius: parent.radius
              color: Colors.primary
            }
          }
          MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onPositionChanged: function(mouse) {
              if (pointerGate.moved(resultRow, mouse)) view.controller.selectedIndex = resultRow.index
            }
            onClicked: view.controller.activateAt(resultRow.index)
          }
          }
        }
      }
      Rectangle {
        objectName: "castLauncherScrollbar"
        visible: resultsList.visible && resultsList.contentHeight > resultsList.height
        anchors.right: resultsList.right
        anchors.rightMargin: -7
        width: 2
        height: Math.max(24, resultsList.height * resultsList.height / Math.max(1, resultsList.contentHeight))
        y: sectionLabel.height + (themePreviewPanel.visible ? themePreviewPanel.height + 10 : 0)
          + Math.max(0, Math.min(1, resultsList.contentY / Math.max(1, resultsList.contentHeight - resultsList.height))) * (resultsList.height - height)
        radius: 1
        color: Colors.text_alt
        opacity: 0.25
      }
      Rectangle {
        id: previewHost
        objectName: "castLauncherPreview"
        visible: view.controller.previewPane !== null && !view.controller.detailMode && !view.controller.promptMode && view.controller.bodyContent === null
        anchors { top: parent.top; right: parent.right; bottom: parent.bottom }
        width: view.controller.previewPaneWidth
        radius: 12
        color: Colors.surface_alt
        clip: true
        Loader {
          anchors { fill: parent; margins: 14 }
          active: previewHost.visible
          sourceComponent: view.controller.previewPane
        }
      }
      Loader {
        objectName: "castLauncherDetail"
        anchors.fill: parent
        visible: view.controller.detailMode
        active: view.controller.detailMode
        sourceComponent: view.controller.detailContent
      }
      Loader {
        objectName: "castLauncherBodyContent"
        anchors.fill: parent
        visible: view.controller.bodyContent !== null && !view.controller.detailMode && !view.controller.promptMode
        active: visible
        sourceComponent: view.controller.bodyContent
      }
      Column {
        anchors.centerIn: parent
        visible: view.controller.results.length === 0 && !view.controller.promptMode && !view.controller.detailMode && view.controller.bodyContent === null
        spacing: 12
        LoadingSpinner {
          anchors.horizontalCenter: parent.horizontalCenter
          visible: view.controller.loading
          color: Colors.text_alt
          size: 24
        }
        Text {
          text: view.controller.loading ? view.controller.loadingText : view.controller.emptyText
          font.family: view.uiFont
          font.pixelSize: 14
          color: Colors.text_alt
        }
      }
      Column {
        id: passwordPrompt
        objectName: "castLauncherPasswordPrompt"
        anchors.centerIn: parent
        width: Math.min(480, parent.width - 48)
        visible: view.controller.promptMode && !view.controller.detailMode
        spacing: 12
        R1Icon {
          anchors.horizontalCenter: parent.horizontalCenter
          glyph: "\uf023"
          font.pixelSize: 24
          color: Colors.primary
        }
        Text {
          width: parent.width
          text: view.controller.promptTitle
          textFormat: Text.PlainText
          font.family: view.uiFont
          font.pixelSize: 17
          font.weight: Font.Medium
          color: Colors.text
          wrapMode: Text.Wrap
          horizontalAlignment: Text.AlignHCenter
        }
        Text {
          objectName: "castLauncherPromptError"
          width: parent.width
          visible: view.controller.promptError !== ""
          text: view.controller.promptError
          textFormat: Text.PlainText
          font.family: view.uiFont
          font.pixelSize: 14
          color: Colors.error_text
          wrapMode: Text.Wrap
          horizontalAlignment: Text.AlignHCenter
        }
      }
    }

    Text {
      id: listError
      objectName: "castLauncherListError"
      anchors { left: parent.left; right: parent.right; bottom: footer.top; leftMargin: 24; rightMargin: 24; bottomMargin: 12 }
      visible: view.controller.listErrorText !== ""
      text: view.controller.listErrorText
      textFormat: Text.PlainText
      wrapMode: Text.Wrap
      font.family: view.uiFont
      font.pixelSize: 14
      color: Colors.error_text
    }

    Item {
      id: footer
      objectName: "castLauncherFooter"
      anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 1 }
      height: 40
      Rectangle { anchors { top: parent.top; left: parent.left; right: parent.right } height: 1; color: Colors.divider; opacity: 0.6 }
      Row {
        objectName: "castLauncherFooterContext"
        anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
        spacing: 8
        Text {
          anchors.verticalCenter: parent.verticalCenter
          visible: view.controller.countShown
          text: view.controller.resultCount + " " + view.controller.countNoun + (view.controller.resultCount === 1 ? "" : "s")
          font.family: view.uiFont
          font.pixelSize: 12
          color: Colors.text_alt
        }
      }
      Row {
        objectName: "castLauncherFooterActions"
        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
        spacing: 8
        Text { visible: !view.controller.promptMode && !view.controller.detailMode && view.controller.bodyContent === null; anchors.verticalCenter: parent.verticalCenter; text: "Navigate"; font.family: view.uiFont; font.pixelSize: 12; color: Colors.text_alt }
        Cast.KeyHint { visible: !view.controller.promptMode && !view.controller.detailMode && view.controller.bodyContent === null; anchors.verticalCenter: parent.verticalCenter; keys: "↑ ↓"; color: Colors.text; fontFamily: view.uiFont }
        Rectangle { visible: !view.controller.promptMode && view.controller.deactivatable; anchors.verticalCenter: parent.verticalCenter; width: 1; height: 14; color: Colors.divider }
        Text { visible: view.controller.deactivatable; anchors.verticalCenter: parent.verticalCenter; text: view.controller.primaryActionText; font.family: view.uiFont; font.pixelSize: 12; color: Colors.text }
        Cast.KeyHint { visible: view.controller.deactivatable; anchors.verticalCenter: parent.verticalCenter; keys: "↵"; color: Colors.text; fontFamily: view.uiFont }
        Repeater {
          model: view.controller.promptMode ? [] : view.controller.itemActions
          delegate: Row {
            required property var modelData
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 14; color: Colors.divider }
            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: {
                const words = (modelData.hint || "").split(" ").slice(1).join(" ")
                return words.charAt(0).toUpperCase() + words.slice(1)
              }
              font.family: view.uiFont
              font.pixelSize: 12
              color: Colors.text_alt
            }
            Cast.KeyHint { anchors.verticalCenter: parent.verticalCenter; keys: (modelData.hint || "").split(" ")[0].replace(/\+/g, " "); color: Colors.text; fontFamily: view.uiFont }
          }
        }
        Repeater {
          model: view.controller.promptMode ? [] : view.controller.bodyFooterActions
          delegate: Row {
            required property var modelData
            required property int index
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Rectangle { visible: index > 0; anchors.verticalCenter: parent.verticalCenter; width: 1; height: 14; color: Colors.divider }
            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: modelData.label || ""
              font.family: view.uiFont
              font.pixelSize: 12
              color: Colors.text_alt
            }
            Cast.KeyHint {
              anchors.verticalCenter: parent.verticalCenter
              keys: modelData.keys || ""
              color: Colors.text
              fontFamily: view.uiFont
            }
          }
        }
        Rectangle { visible: view.hasHeaderAction && !view.controller.promptMode; anchors.verticalCenter: parent.verticalCenter; width: 1; height: 14; color: Colors.divider }
        Text { visible: view.hasHeaderAction && !view.controller.promptMode; anchors.verticalCenter: parent.verticalCenter; text: "Toggle"; font.family: view.uiFont; font.pixelSize: 12; color: Colors.text_alt }
        Cast.KeyHint { visible: view.hasHeaderAction && !view.controller.promptMode; anchors.verticalCenter: parent.verticalCenter; keys: "Tab"; color: Colors.text; fontFamily: view.uiFont }
      }
    }
  }
}
