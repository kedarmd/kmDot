import QtQuick
import Quickshell
import Quickshell.Wayland
import qs

// Most layer windows span the desktop. Blur only the visible card, never the
// fullscreen input surface. The bar and toast stack supply their own regions.
PanelWindow {
  id: window
  color: "transparent"
  property Rectangle glassCard: null
  property Region glassRegion: Region {
    item: window.glassCard
    radius: window.glassCard?.radius ?? 0
  }
  BackgroundEffect.blurRegion: Glass.enabled && visible ? glassRegion : null
}
