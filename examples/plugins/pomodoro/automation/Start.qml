import QtQuick

// Automation action pomodoro.start: starts or resumes the timer in its current mode.
QtObject {
  required property var api

  function run(config, ctx, reply) {
    const s = api.state;
    if (!s) { reply({ error: "Pomodoro is not ready" }); return; }
    s.start();
    reply({ text: "Pomodoro started" });
  }
}
