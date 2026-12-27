import QtQuick
import qs

// Single-line text field on a card: accent border while focused, red with `error`. Enter emits
// `accepted`, Esc `escapePressed` (taken here, so it doesn't reach the panel). A trailing button can be
// placed as a child (anchored right) with `rightInset` keeping the text clear of it.
Rectangle {
  id: root
  property alias text: input.text
  property alias echoMode: input.echoMode
  property alias maximumLength: input.maximumLength
  property string placeholder: ""
  property bool mono: true
  property int fontSize: mono ? Theme.textMd : Theme.textLg
  property int inset: 8         // text inset from the left and right edges
  property int rightInset: 0    // extra room at the right end
  property bool error: false
  readonly property bool editing: input.activeFocus
  signal accepted()
  signal escapePressed()
  signal editingFinished()
  function focusInput() { input.forceActiveFocus(); }

  width: parent?.width ?? 0
  height: 30
  radius: Theme.radiusSm
  color: Theme.card
  border.color: error ? Theme.danger : input.activeFocus ? Theme.accent : Theme.ink(0.14)

  TextInput {
    id: input
    x: root.inset
    width: parent.width - 2 * root.inset - root.rightInset
    anchors.verticalCenter: parent.verticalCenter
    clip: true
    selectByMouse: true
    font.family: root.mono ? Theme.mono : Theme.font
    font.pixelSize: root.fontSize
    color: Theme.fg
    onAccepted: root.accepted()
    onEditingFinished: root.editingFinished()
    Keys.onEscapePressed: root.escapePressed()
    Text { visible: !input.text && root.placeholder !== ""; text: root.placeholder; font: input.font; color: Theme.ink(0.4) }
  }
}
