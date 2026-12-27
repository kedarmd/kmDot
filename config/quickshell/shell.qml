import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Wayland
import "components"
import "menu"
import "modules"

Scope {
  id: shellRoot

  property var activeLauncher: null
  property var openingSurface: null
  property bool hasNotifications: false
  property var pendingNotificationRefreshes: ({})
  property BarPopupHost barPopupHost: BarPopupHost { bars: barWindows.instances }
  property var overlaySurfaces: []

  function registerSurface(surface) {
    if (!surface || shellRoot.overlaySurfaces.indexOf(surface) >= 0) return
    shellRoot.overlaySurfaces = shellRoot.overlaySurfaces.concat([surface])
  }
  property KmdotLauncher kmdotLauncher: KmdotLauncher { scope: shellRoot }
  property SystemLauncher systemLauncher: SystemLauncher { scope: shellRoot }
  property ThemeLauncher themeLauncher: ThemeLauncher { scope: shellRoot }
  property ConnectionsLauncher connectionsLauncher: ConnectionsLauncher { scope: shellRoot }
  property WifiLauncher wifiLauncher: WifiLauncher { scope: shellRoot }
  property BluetoothLauncher bluetoothLauncher: BluetoothLauncher { scope: shellRoot }
  property WifiDropdown wifiDropdown: WifiDropdown { scope: shellRoot; barHost: shellRoot.barPopupHost }
  property BluetoothDropdown bluetoothDropdown: BluetoothDropdown { scope: shellRoot }
  property WifiAddPopup wifiAddPopup: WifiAddPopup { scope: shellRoot }
  property BluetoothAddPopup bluetoothAddPopup: BluetoothAddPopup { scope: shellRoot }
  property ConfirmPopup confirmPopup: ConfirmPopup { scope: shellRoot }
  property KeybindsLauncher keybindsLauncher: KeybindsLauncher { scope: shellRoot }
  property ClipboardLauncher clipboardLauncher: ClipboardLauncher { scope: shellRoot }
  property WallpaperLauncher wallpaperLauncher: WallpaperLauncher { scope: shellRoot }
  property SystemMonitorLauncher systemMonitorLauncher: SystemMonitorLauncher { scope: shellRoot }
  property PackageManagerLauncher packageInstallLauncher: PackageManagerLauncher { scope: shellRoot; uninstallMode: false }
  property PackageManagerLauncher packageRemoveLauncher: PackageManagerLauncher { scope: shellRoot; uninstallMode: true }
  property SystemUpgradeLauncher systemUpgradeLauncher: SystemUpgradeLauncher { scope: shellRoot }
  property BatteryPopup batteryPopup: BatteryPopup { scope: shellRoot; barHost: shellRoot.barPopupHost }
  property VolumePopup volumePopup: VolumePopup { scope: shellRoot; barHost: shellRoot.barPopupHost }
  property CalendarPopup calendarPopup: CalendarPopup { scope: shellRoot; barHost: shellRoot.barPopupHost }
  property ServerModeDropdown serverModeDropdown: ServerModeDropdown { scope: shellRoot }
  property AiUsagePopup aiUsagePopup: AiUsagePopup { scope: shellRoot; barHost: shellRoot.barPopupHost }
  property BarMorePopup barMorePopup: BarMorePopup { scope: shellRoot; barHost: shellRoot.barPopupHost }
  property DisplayPopup displayPopup: DisplayPopup { scope: shellRoot }
  property NotificationCenter notificationCenter: NotificationCenter { scope: shellRoot; barHost: shellRoot.barPopupHost }
  property NotificationPopup notificationPopup: NotificationPopup { scope: shellRoot }
  property NotificationReplyPopup notificationReplyPopup: NotificationReplyPopup { scope: shellRoot }
  property OSDBase volumeOsd: OSDBase { sockName: "kmdot-osd-volume"; kind: "volume" }
  property OSDBase brightnessOsd: OSDBase { sockName: "kmdot-osd-brightness"; kind: "brightness" }
  property OSDBase microphoneOsd: OSDBase { sockName: "kmdot-osd-mic"; kind: "microphone" }

  // Resolve native notification objects by ID at the point of use. UI models
  // keep scalar IDs only; storing QObject wrappers in ListModel roles can leave
  // delegates holding stale references after replacement or dismissal.
  function notificationById(id) {
    const tracked = notifServer.trackedNotifications.values || []
    for (let i = 0; i < tracked.length; i++) {
      if (tracked[i].id === id) return tracked[i]
    }
    return null
  }

  // Quickshell 0.3.1 updates a replaced notification object in place without
  // emitting NotificationServer.notification again. Coalesce its property
  // change signals so the scalar UI models receive one fresh snapshot.
  function scheduleNotificationRefresh(id) {
    const key = String(id)
    if (shellRoot.pendingNotificationRefreshes[key]) return

    const pending = Object.assign({}, shellRoot.pendingNotificationRefreshes)
    pending[key] = true
    shellRoot.pendingNotificationRefreshes = pending

    Qt.callLater(() => {
      const next = Object.assign({}, shellRoot.pendingNotificationRefreshes)
      delete next[key]
      shellRoot.pendingNotificationRefreshes = next

      const notification = shellRoot.notificationById(id)
      if (!notification) return
      shellRoot.notificationPopup.updateNotification(notification)
      shellRoot.notificationCenter.addToHistory(notification)
    })
  }

  // Overlay coordinator: every PopupBase, LauncherBase, WallpaperLauncher, and
  // KmdotLauncher registers itself on completion. The toast (notificationPopup)
  // is excluded — it stacks above cards and never closes them.
  function closeAllExcept(except) {
    const previousOpening = shellRoot.openingSurface
    shellRoot.openingSurface = except
    for (const surface of shellRoot.overlaySurfaces) {
      if (!surface || surface === except) continue
      if (surface.closeLauncher) surface.closeLauncher()
      else if (surface.close) surface.close()
    }
    shellRoot.openingSurface = previousOpening
  }

  NotificationServer {
    id: notifServer
    keepOnReload: true
    actionsSupported: true
    bodySupported: true
    imageSupported: true
    inlineReplySupported: true
    bodyMarkupSupported: false
    bodyHyperlinksSupported: false
    bodyImagesSupported: false
    actionIconsSupported: false

    onNotification: notification => {
      notification.tracked = true
      shellRoot.hasNotifications = true
      shellRoot.notificationPopup.addNotification(notification)
      if (shellRoot.notificationCenter)
        shellRoot.notificationCenter.addToHistory(notification)
    }
  }

  // Replacements mutate the tracked Notification QObject in place. Keep the
  // toast/history models as scalar snapshots and refresh them when those
  // native properties change; the Connections target follows model lifetime.
  Instantiator {
    model: notifServer.trackedNotifications

    delegate: Connections {
      required property var modelData
      target: modelData
      function onAppNameChanged() { shellRoot.scheduleNotificationRefresh(modelData.id) }
      function onAppIconChanged() { shellRoot.scheduleNotificationRefresh(modelData.id) }
      function onDesktopEntryChanged() { shellRoot.scheduleNotificationRefresh(modelData.id) }
      function onSummaryChanged() { shellRoot.scheduleNotificationRefresh(modelData.id) }
      function onBodyChanged() { shellRoot.scheduleNotificationRefresh(modelData.id) }
      function onUrgencyChanged() { shellRoot.scheduleNotificationRefresh(modelData.id) }
      function onActionsChanged() { shellRoot.scheduleNotificationRefresh(modelData.id) }
      function onHasInlineReplyChanged() { shellRoot.scheduleNotificationRefresh(modelData.id) }
      function onHintsChanged() { shellRoot.scheduleNotificationRefresh(modelData.id) }
    }
  }

  LockController { id: lockController }

  IpcHandler {
    target: "displayBrightness"
    function increase(): void { DisplayState.nudgeBar(1) }
    function decrease(): void { DisplayState.nudgeBar(-1) }
  }

  Timer {
    interval: 3000
    repeat: true
    running: true
    onTriggered: {
      if (shellRoot.hasNotifications
          && (notifServer.trackedNotifications.values || []).length === 0)
        shellRoot.hasNotifications = false
    }
  }

  Connections {
    target: shellRoot.notificationCenter
    function onOpenedChanged() {
      if (shellRoot.notificationCenter.opened) {
        shellRoot.hasNotifications = false
        shellRoot.notificationPopup.dismissAll()
      }
    }
  }

  Component.onCompleted: {
    // The migrated launcher's Wayland surfaces require a full process restart
    // for source changes. Theme/config data still refresh through FileView.
    Quickshell.watchFiles = false
    // Force-instantiate the calendar popup at startup so its 30-min resync
    // timer (and the initial ICS fetch) run even if it's never opened.
    calendarPopup
  }

  Variants {
    id: barWindows
    model: Quickshell.screens

GlassWindow {
        id: barWindow
        readonly property var dropdownTriggers: [clockModule, usageModule, networkModule, audioModule, batteryModule, dndModule, moreModule]
        required property var modelData
        screen: modelData

        anchors {
          top: true
          left: true
          right: true
        }

        color: Glass.bar
        glassRegion: Region { item: barWindow.contentItem }
        implicitHeight: Tokens.barHeight
        exclusionMode: ExclusionMode.Auto

        Rectangle {
          anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
          height: 1
          color: Glass.edge
        }

      IpcHandler {
        target: "notifications"

        function togglePanel(): void {
          shellRoot.notificationCenter.toggle()
        }

        function toggleDnd(): void {
          DnDState.dndEnabled = !DnDState.dndEnabled
        }

        function clearAll(): void {
          shellRoot.notificationCenter.clearAll()
        }

        function dismiss(id: string): void {
          const n = notifServer.trackedNotifications.values
          for (let i = 0; i < n.length; i++) {
            if (String(n[i].id) === id) { n[i].dismiss(); break }
          }
        }

        function isDnd(): bool {
          return DnDState.dndEnabled
        }
      }

      Row {
        id: leftGroup
        anchors {
          left: parent.left
          leftMargin: 12
          verticalCenter: parent.verticalCenter
        }
        spacing: 8

        Kmdot {}
        Rectangle { width: 1; height: 16; color: Colors.muted; opacity: 0.65; anchors.verticalCenter: parent.verticalCenter }
        Workspaces {}
      }

      BarIsland {
        anchors {
          horizontalCenter: parent.horizontalCenter
          verticalCenter: parent.verticalCenter
        }
        Clock {
          id: clockModule
          popupRef: calendarPopup
        }
      }

      Row {
        id: rightGroup
        anchors {
          right: parent.right
          rightMargin: 12
          verticalCenter: parent.verticalCenter
        }
        spacing: 4

        BarIsland {
          visible: SystemStatsState.anyEnabled
          SystemStats { launcherRef: systemMonitorLauncher }
        }
        Rectangle { visible: SystemStatsState.anyEnabled; width: 1; height: 16; color: Colors.muted; opacity: 0.65; anchors.verticalCenter: parent.verticalCenter }
        BarIsland {
          AiUsage { id: usageModule; popupRef: aiUsagePopup; active: aiUsagePopup.opened }
        }
        Rectangle { width: 1; height: 16; color: Colors.muted; opacity: 0.65; anchors.verticalCenter: parent.verticalCenter }
        BarIsland {
          Network { id: networkModule; popupRef: wifiDropdown; active: wifiDropdown.opened }
          Audio { id: audioModule; popupRef: volumePopup; active: volumePopup.opened }
          Battery { id: batteryModule; popupRef: batteryPopup; active: batteryPopup.opened }
        }
        Rectangle { width: 1; height: 16; color: Colors.muted; opacity: 0.65; anchors.verticalCenter: parent.verticalCenter }
        BarIsland {
          Dnd {
            id: dndModule
            hasNotifications: shellRoot.hasNotifications
            popupRef: notificationCenter
            panelOpened: notificationCenter.opened
          }
          BarModule {
            id: moreModule
            glyph: "\uf141"
            popupRef: barMorePopup
            sock: "kmdot-bar-more"
            active: barMorePopup.opened
          }
        }
      }
    }
  }
}
