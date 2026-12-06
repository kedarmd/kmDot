import QtQuick
import qs

// Design-system text. Defaults to the shell UI font, body size and primary
// text color; override only what differs (font.pixelSize: Tokens.textCaption,
// color: Colors.text_alt, ...).
Text {
  color: Tokens.on_surface
  font.family: Tokens.fontUi
  font.pixelSize: Tokens.textBody
}
