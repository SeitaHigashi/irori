import QtQuick
import qs
import qs.bar

// Labelled button (Edit, Rescan, Save, Done…): `primary` = the accent one, `flat` = no fill, dimmed text.
// `pad` is the horizontal room around the label. For the small hover-only row buttons use TextButton.
Rectangle {
  id: root
  property string text
  property bool primary: false
  property bool flat: false
  property int pad: 24
  property int fontSize: Theme.textMd
  signal clicked()
  width: lbl.implicitWidth + pad
  height: 30
  radius: Theme.radiusSm
  opacity: enabled ? 1 : 0.4
  color: primary ? Theme.accent : flat ? "transparent" : Theme.subtle
  StateLayer { area: hit; accent: root.primary }
  Label {
    id: lbl
    anchors.centerIn: parent
    text: root.text
    font.pixelSize: root.fontSize
    font.weight: root.primary ? Font.DemiBold : Font.Normal
    color: root.primary ? Theme.onAccent : root.flat ? Theme.fgDim : Theme.fg
  }
  MouseArea { id: hit; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
