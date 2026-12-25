import QtQuick
import Quickshell
import Quickshell.Io
import "../components"
import "../components/format.js" as Format
import "../launcher/plugin/compat" as CastCompat
import qs

LauncherBase {
  id: root

  sockName: "kmdot-clipboard"
  title: "Clipboard"
  searchPlaceholder: "Search clipboard history…"
  headerTitle: "Clipboard"
  cardHeight: 520
  cardWidth: 960
  previewPaneWidth: 340
  primaryActionText: "Copy"
  footerHint: ""
  footerActionText: root.loading || root.pool.length === 0 ? "" : "Clear history"
  footerActionVisible: false
  emptyText: root.pool.length === 0 ? "Copy text or an image to see it here." : "No matching entries"
  emptyIconName: "clipboard"
  loadingText: "Loading clipboard…"
  // Day groups only while browsing; a search result is ranked, not chronological.
  sectionRole: root.query === "" ? "group" : ""
  previewPane: preview

  function refreshItems() {
    root.loading = true
    root.pool = []
    listProc.exec(["sh", "-c", "$HOME/.config/kmdot/quickshell/scripts/clipboard-list.sh"])
  }

  function dayGroup(epoch) {
    const now = new Date()
    const startToday = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime() / 1000
    if (epoch >= startToday) return "Today"
    if (epoch >= startToday - 86400) return "Yesterday"
    return "Earlier"
  }

  function addLine(line) {
    const raw = String(line)
    if (!raw.trim()) return
    const parts = raw.split("\t")
    if (parts.length < 4) return

    const hash = parts[0]
    const epoch = parseInt(parts[2], 10) || 0
    const isImage = parts[1] === "img"
    const preview = parts.length > 4 ? parts[4] : ""
    const body = parts.length > 5 ? parts[5] : ""
    const detail = parts.length > 6 ? parts[6] : ""
    const imageSource = parts.length > 7 ? parts[7] : preview

    root.pool = root.pool.concat([{
      hash: hash,
      label: parts[3] || (isImage ? "Image" : "(empty)"),
      subtitle: Format.relativeTimeLong(epoch),
      group: root.dayGroup(epoch),
      text: body,
      glyph: isImage ? "\uf03e" : "\uf0ea",
      icon: isImage ? preview : "",
      imageSource: isImage ? imageSource : "",
      detail: detail,
      isImage: isImage
    }])
  }

  function copyItem(item) {
    if (item && item.hash)
      root.runCommand("$HOME/.config/kmdot/quickshell/scripts/clipboard-copy.sh " + item.hash)
  }

  Process {
    id: listProc
    stdout: SplitParser {
      splitMarker: "\n"
      onRead: function(data) { root.addLine(data) }
    }
    onExited: root.loading = false
  }

  Process {
    id: clearProc
    onExited: root.refreshItems()
  }

  onActivated: function(item) {
    root.copyItem(item)
    root.closeLauncher()
  }

  onFooterActionClicked: {
    clearProc.exec(["sh", "-c", "$HOME/.config/kmdot/quickshell/scripts/clipboard-clear.sh"])
  }

  Component {
    id: preview

    Item {
      readonly property var item: root.selectedItem
      readonly property bool isLink: !!item && !item.isImage && /^https?:\/\/\S+$/.test(item.label.trim())

      Image {
        visible: !!parent.item && parent.item.isImage
        anchors { top: parent.top; left: parent.left; right: parent.right; bottom: caption.top; bottomMargin: 12 }
        source: parent.item && parent.item.isImage ? parent.item.imageSource : ""
        fillMode: Image.PreserveAspectFit
        asynchronous: true
      }

      Text {
        visible: !!parent.item && !parent.item.isImage
        anchors { top: parent.top; left: parent.left; right: parent.right; bottom: caption.top; bottomMargin: 12 }
        text: !parent.item ? "" : parent.item.text !== "" ? parent.item.text : parent.item.label
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        elide: Text.ElideRight
        font.family: CastCompat.Style.font.menuFamily
        font.pixelSize: 13
        color: parent.isLink ? Colors.primary : Colors.text
      }

      Text {
        id: caption
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        text: !parent.item ? "" : parent.item.isImage && parent.item.detail !== ""
          ? parent.item.detail : parent.item.isImage ? "Image" : parent.isLink ? "Link" : "Text"
        font.family: CastCompat.Style.font.menuFamily
        font.pixelSize: 12
        color: Colors.text_alt
        elide: Text.ElideRight
      }
    }
  }
}
