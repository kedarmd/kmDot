import QtQuick
import Quickshell
import Quickshell.Io

// Debounced persistent JSON file wrapper around FileView + JsonAdapter.
// Consumers pass `path` and `adapter: JsonAdapter { ... }`.
FileView {
  id: root

  watchChanges: true
  onFileChanged: reloadTimer.restart()
  onAdapterUpdated: writeTimer.restart()
  onLoadFailed: error => {
    if (error === FileViewError.FileNotFound) writeTimer.restart()
  }

  property Timer reloadTimer: Timer {
    interval: 100
    repeat: false
    onTriggered: root.reload()
  }

  property Timer writeTimer: Timer {
    interval: 100
    repeat: false
    onTriggered: root.writeAdapter()
  }
}
