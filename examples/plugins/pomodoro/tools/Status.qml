import QtQuick

// AI tool pomodoro.status: run(args, reply) is called when an AI asks; reply({ text, data }) answers once.
QtObject {
  required property var api
  function run(args, reply) {
    const s = api.state;
    reply({ data: { mode: s.mode, running: s.running, remaining: s.format(s.remaining(Date.now())) } });
  }
}
