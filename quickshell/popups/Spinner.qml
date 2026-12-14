import QtQuick
import qs
import qs.bar

// Busy indicator; spins only while visible (and not with reduced motion).
Icon {
  id: root
  code: 0xF0772   // loading
  font.pixelSize: Theme.iconSm
  color: Theme.accent
  RotationAnimator on rotation {
    running: root.visible && Theme.animMs > 0
    from: 0; to: 360
    duration: 900
    loops: Animation.Infinite
  }
}
