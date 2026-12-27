import QtQuick
import qs

// The bar owns the action; this input-only proxy exists on the open overlay.
MouseArea {
  id: area
  required property Item trigger
  required property var activePage
  readonly property var popup: trigger.popupRef
  x: {
    // Track changes to the bar's groups, including battery text and monitor size.
    let left = 0
    for (let item = trigger; item; item = item.parent) left += item.x
    return left
  }
  width: trigger.width
  height: Tokens.barHeight
  z: 1
  hoverEnabled: true
  cursorShape: Qt.PointingHandCursor
  onEntered: if (activePage !== popup) dwell.restart()
  onExited: dwell.stop()
  onPressed: dwell.stop()
  onClicked: trigger.openPopup()
  onWheel: wheel => { if (trigger.wheeled) trigger.wheeled(wheel) }

  Timer {
    id: dwell
    interval: 75
    onTriggered: {
      if (!area.enabled || !area.containsMouse || area.activePage === area.popup) return
      area.popup.anchorItem = area.trigger
      area.popup.open()
    }
  }
}
