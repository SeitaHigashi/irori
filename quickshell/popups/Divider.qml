import QtQuick
import qs

// 1px rule across the parent (between panel sections; rows use a fainter color: Theme.ink(0.06)).
Rectangle {
  width: parent?.width ?? 0
  height: 1
  color: Theme.outline
}
