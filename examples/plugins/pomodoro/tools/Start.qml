import QtQuick

// AI tool pomodoro.start: starts (or resumes) the timer in the current mode.
QtObject {
  required property var api
  function run(args, reply) {
    api.state.start();
    reply({ text: "Started the " + api.state.mode + " timer: " + api.state.format(api.state.remaining(Date.now())) + " left" });
  }
}
