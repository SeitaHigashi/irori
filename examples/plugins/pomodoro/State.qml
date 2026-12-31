import QtQuick
import Quickshell

// Shared by the element, tile and panel on every monitor. No ticking here: a running timer is
// an end time, and one single-shot Timer fires at that time to notify and switch the mode.
QtObject {
  id: s
  required property var api
  readonly property int focusMin: api.settings.focusMin ?? 25
  readonly property int breakMin: api.settings.breakMin ?? 5

  property string mode: "focus"            // or "break"
  property bool running: false
  property double endsAt: 0                // running: when it ends (ms since epoch)
  property double left: focusMin * 60000   // paused / stopped: ms left
  signal finished(string mode)             // a focus or break period just ended (Automation trigger)

  // A new length from Settings shows at once unless the timer is running.
  onFocusMinChanged: if (!running && mode === "focus") reset()
  onBreakMinChanged: if (!running && mode === "break") reset()

  function length(m) { return (m === "break" ? breakMin : focusMin) * 60000; }
  function remaining(now) { return running ? Math.max(0, endsAt - now) : left; }
  function format(ms) {
    const t = Math.ceil(ms / 1000);
    return String(Math.floor(t / 60)).padStart(2, "0") + ":" + String(t % 60).padStart(2, "0");
  }

  function start() { endsAt = Date.now() + left; running = true; }
  function pause() { left = remaining(Date.now()); running = false; }
  function toggle() { running ? pause() : start(); }
  function reset() { running = false; left = length(mode); }
  function setMode(m) { mode = m; reset(); }

  property Timer end: Timer {
    running: s.running
    interval: Math.max(1, s.endsAt - Date.now())
    onTriggered: {
      const done = s.mode;
      const next = done === "focus" ? "break" : "focus";
      Quickshell.execDetached(["notify-send", "-a", "Pomodoro",
        next === "break" ? "Focus done" : "Break over", next === "break" ? "Take a break." : "Back to it."]);
      s.finished(done);
      s.setMode(next);
    }
  }
}
