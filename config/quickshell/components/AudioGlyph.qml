import QtQuick
import qs
import "nerdicons.js" as NerdIcons

// Compact Nerd Font glyph used by the per-device audio controls.
Label {
  id: root
  property bool isInput: false
  property bool muted: false
  text: NerdIcons.normalizeGlyph(root.isInput ? "\uf130" : (root.muted ? "\uf026" : "\uf028"))
  font.family: Tokens.fontGlyph
  font.pixelSize: Tokens.textSubtitle
  horizontalAlignment: Text.AlignHCenter
  verticalAlignment: Text.AlignVCenter
  color: root.color
}
