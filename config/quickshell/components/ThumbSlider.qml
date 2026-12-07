import QtQuick
import qs

// Launcher-styled slider with a visible thumb and 8px primary track.
SliderBar {
  width: parent ? parent.width : 0
  height: 40
  trackHeight: 8
  barRadius: 4
  thumbVisible: true
  thumbSize: 16
  trackColor: Colors.surface_alt
  fillColor: Colors.primary
  thumbColor: Colors.surface_high
  thumbBorderColor: Colors.primary
}
