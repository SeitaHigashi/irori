import QtQuick
import qs

// Nerd Font glyph: Icon { code: 0xF0928 }
Text {
  property int code
  text: String.fromCodePoint(code)
  color: Theme.fg
  font.family: Theme.mono
  font.pixelSize: Theme.iconLg
  verticalAlignment: Text.AlignVCenter
}
