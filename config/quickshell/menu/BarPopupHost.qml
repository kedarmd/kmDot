import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import "../components"
import "../components/popuppos.js" as Pos

// One mapped surface for the bar dropdowns. Pages keep their own natural
// dimensions; only the viewport interpolates, so text never reflows in flight.
GlassWindow {
  id: host
  property var current: null
  glassCard: frame
  readonly property bool opened: !!current?.opened
  readonly property alias viewport: frame
  readonly property bool moving: settle.running && !Tokens.reducedMotion
  readonly property real targetX: !current ? 0 : current.anchorX < 0
    ? width - current.cardWidth - 16
    : Pos.cardXFor(current.anchorX, current.cardWidth, screen, current.anchorGlobal)

  screen: current?.screen ?? Pos.primaryScreen(Quickshell.screens)
  SurfacePresentation { id: presentation; opened: host.opened }
  visible: presentation.presented
  focusable: true
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
  WlrLayershell.exclusionMode: ExclusionMode.Ignore
  anchors { top: true; bottom: true; left: true; right: true }
  // Exclusive keyboard layers can also retain pointer focus on Hyprland.
  // Mirror only the calendar and dropdown group into this layer's input region.
  property var bars: []
  readonly property var triggers: {
    for (const bar of bars) if (bar.screen === screen) return bar.dropdownTriggers
    return []
  }
  mask: Region {
    y: Tokens.barHeight
    width: host.width
    height: Math.max(0, host.height - y)
    Region { item: targets.count ? targets.itemAt(0) : null }
    Region {
      x: targets.count > 1 ? targets.itemAt(1)?.x ?? 0 : 0
      width: targets.count > 1 ? host.width - x : 0
      height: Tokens.barHeight
    }
  }

  Repeater {
    id: targets
    model: host.triggers
    delegate: BarPopupHover {
      required property var modelData
      trigger: modelData
      activePage: host.current
      enabled: host.opened && trigger.clickable !== false
    }
  }

  function present(next) {
    const previous = current
    const switchPage = opened && previous !== next && previous.screen === next.screen && !Tokens.reducedMotion
    if (switchPage) {
      const direction = next.anchorX >= previous.anchorX ? 1 : -1
      previous.slide(-direction, false)
      next.slide(direction, true)
      settle.restart()
    } else {
      settle.stop()
      next.slide(0, true)
    }
    current = next
  }

  Timer { id: settle; interval: Tokens.motionEmphasized }
  MouseArea { anchors.fill: parent; onClicked: host.current.close() }

  component Morph: NumberAnimation { duration: Tokens.motionEmphasized; easing.type: Tokens.motionEasing }
  CardShadow { targetCard: frame; visible: Glass.enabled }
  Rectangle {
    id: frame
    x: host.targetX
    y: Tokens.barHeight + Tokens.barGap
    width: host.current?.cardWidth ?? 0
    height: host.current?.pageHeight ?? 0
    radius: host.current?.cardRadius ?? 20
    color: Glass.panel
    border.width: host.current?.cardBorderWidth ?? 1
    border.color: host.current?.cardBorderColor ?? Glass.edge
    clip: true
    opacity: host.opened ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Tokens.motionStandard; easing.type: Tokens.motionEasing } }
    Behavior on x { enabled: host.moving; Morph {} }
    Behavior on width { enabled: host.moving; Morph {} }
    Behavior on height { enabled: host.moving; Morph {} }
    MouseArea { anchors.fill: parent; z: -1 }
  }
}
