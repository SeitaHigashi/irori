import QtQuick

// "At a time" trigger: fires at the next local occurrence of config.at (HH:MM) on the days
// config.days allows (everyday / weekdays / weekends). One single-shot Timer re-armed for the next
// occurrence; no polling. Recreated whenever the automation changes, so config is fixed for its life.
QtObject {
  id: root
  required property var config
  required property var api
  signal triggered(var payload)

  property Timer timer: Timer {
    onTriggered: {
      root.triggered({ at: String(root.config.at) });
      root.arm();
    }
  }

  function parse() {
    const m = /^([01]\d|2[0-3]):([0-5]\d)$/.exec(String(config.at ?? ""));
    return m ? { h: Number(m[1]), m: Number(m[2]) } : null;
  }
  function allowed(d) {
    const days = String(config.days ?? "everyday");
    if (days === "weekdays") return d.getDay() >= 1 && d.getDay() <= 5;
    if (days === "weekends") return d.getDay() === 0 || d.getDay() === 6;
    return true;
  }
  function nextDate(now) {
    const t = parse();
    if (!t) return null;
    const d = new Date(now.getFullYear(), now.getMonth(), now.getDate(), t.h, t.m, 0, 0);
    for (let i = 0; i < 8; i++) {
      if (d.getTime() > now.getTime() && allowed(d)) return d;
      d.setDate(d.getDate() + 1);
      d.setHours(t.h, t.m, 0, 0);
    }
    return null;
  }
  function arm() {
    timer.stop();
    const d = nextDate(new Date());
    if (!d) return;
    timer.interval = Math.max(1, d.getTime() - Date.now());
    timer.start();
  }
  Component.onCompleted: arm()
}
