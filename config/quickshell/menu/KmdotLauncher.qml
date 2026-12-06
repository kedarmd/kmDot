import QtQuick
import "../launcher/plugin"

// The shell owns lifecycle, shortcuts and coordination; the vendored launcher
// owns search, actions, persistence and its Raycast-style presentation.
Launcher {
  id: root
  Component.onCompleted: {
    if (root.scope && root.scope.registerSurface) root.scope.registerSurface(root)
  }
}
