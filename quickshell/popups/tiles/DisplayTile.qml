pragma ComponentBehavior: Bound
import QtQuick
import qs.popups
import qs.services

CcTile {
  name: "Display"
  order: 100
  code: Display.mode === "mirror" ? 0xF0191 : Display.mode === "internal" ? 0xF0322 : Display.hasExternal ? 0xF037A : 0xF0379
  on: Display.hasExternal
  sub: Display.label
  page: Display.hasExternal ? "DisplayPage" : ""
  function toggle() { if (Display.hasExternal) Display.set(Display.mode === "mirror" ? "extend" : "mirror"); }
}
