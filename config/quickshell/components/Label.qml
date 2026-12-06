import QtQuick
import qs

// Design-system text. `role` selects the typographic style so call sites say
// what the text IS instead of repeating size/weight/color:
//   body (default) · title · heading · subtitle · caption · section · hint · error
// Any property can still be overridden at the call site.
Text {
  id: root
  property string role: "body"

  readonly property bool _strong: role === "title" || role === "heading" || role === "subtitle" || role === "section"
  readonly property bool _small: role === "caption" || role === "section" || role === "hint" || role === "error"

  font.family: Tokens.fontUi
  font.pixelSize: role === "title" ? Tokens.textTitle
    : role === "heading" ? Tokens.textHeading
    : role === "subtitle" ? Tokens.textSubtitle
    : _small ? Tokens.textCaption
    : Tokens.textBody
  font.weight: _strong ? Font.DemiBold : Font.Normal
  color: role === "caption" || role === "section" ? Tokens.on_surface_variant
    : role === "hint" ? Tokens.mutedText
    : role === "error" ? Tokens.errorText
    : Tokens.on_surface
  wrapMode: role === "error" ? Text.Wrap : Text.NoWrap
}
