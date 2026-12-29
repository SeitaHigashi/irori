import QtQuick

// The Tab ring's synthetic events, for a window that shows the ring (Bar, Sheet). Sent after the ring's key
// handler returned: they can close the panel, and a ring destroyed inside its own handler crashes Quickshell.
// `host` needs `synthing` (the click moves the pointer: not the user's), `pointerInside` and `pointerAt()`.
Item {
  id: root
  property var ev: null
  function events() {
    if (!ev) ev = Qt.createQmlObject("import QtTest; TestEvent {}", root);
    return ev;
  }
  function key(code, text, modifiers) {
    Qt.callLater(() => {
      if (text && text >= " ") events().keyClickChar(text, modifiers, -1);
      else events().keyClick(code, modifiers, -1);
    });
  }
  function click(item, host, done) {
    Qt.callLater(() => {
      const wasHover = host.pointerInside, at = host.pointerAt();
      host.synthing = true;
      // Move there first: a press alone sets containsMouse without Qt tracking the hover, so it never leaves.
      events().mouseMove(item, item.width / 2, item.height / 2, -1, Qt.NoButton, Qt.NoModifier);
      events().mouseClick(item, item.width / 2, item.height / 2, Qt.LeftButton, Qt.NoModifier, -1);
      // Hover went to the clicked control: put it back under the real pointer (off the window if there is none).
      events().mouseMove(root, wasHover ? at.x : -100, wasHover ? at.y : -100, -1, Qt.NoButton, Qt.NoModifier);
      host.synthing = false;
      done();
    });
  }
}
