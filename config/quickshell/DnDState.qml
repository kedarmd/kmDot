pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "components"

Singleton {
  id: root

  property bool dndEnabled: false

  JsonState {
    path: Quickshell.statePath("dnd-state.json")
    adapter: JsonAdapter {
      id: jsonAdapter
      property bool dndEnabled: false
    }
  }

  Connections {
    target: jsonAdapter
    function onDndEnabledChanged() { root.dndEnabled = jsonAdapter.dndEnabled }
  }

  onDndEnabledChanged: {
    if (jsonAdapter.dndEnabled !== dndEnabled) jsonAdapter.dndEnabled = dndEnabled
  }
}
