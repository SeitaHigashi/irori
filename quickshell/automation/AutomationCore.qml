pragma Singleton
import QtQuick
import Quickshell
import qs.services
import "fields.js" as Fields

// irori's own Automations: the triggers and actions every install has, listed next to the enabled
// plugins' ones by services/Automation.qml. A trigger has a QML component that emits `triggered(payload)`
// (components in this folder, instantiated per enabled automation by AutomationTrigger); an action has
// run(config, ctx, reply) and replies { text } or { error }. Both take their form rows from `fields`.
Singleton {
  id: root

  function norm(fields) {
    const r = Fields.normalizeFields(fields);
    return r.ok ? r.fields : [];
  }
  function f(key, label, type, def, extra) {
    return Object.assign({ key: key, label: label, type: type, default: def }, extra || {});
  }

  // ---- trigger summaries (the one-line name shown in lists and headings) ----
  function sumTime(c) { return "At " + c.at; }
  function sumStartup() { return "When irori starts"; }
  function sumNotification(c) { return c.app ? "When " + c.app + " notifies" : "When a notification arrives"; }
  function sumMonitorOn(c) { return c.monitor ? "When " + c.monitor + " connects" : "When a monitor connects"; }
  function sumMonitorOff(c) { return c.monitor ? "When " + c.monitor + " disconnects" : "When a monitor disconnects"; }
  function sumNetworkUp(c) { return c.network ? "When " + c.network + " connects" : "When the network connects"; }
  function sumNetworkDown(c) { return c.network ? "When " + c.network + " disconnects" : "When the network disconnects"; }
  function sumBluetoothOn(c) { return c.device ? "When " + c.device + " connects" : "When a Bluetooth device connects"; }
  function sumBluetoothOff(c) { return c.device ? "When " + c.device + " disconnects" : "When a Bluetooth device disconnects"; }
  function sumIdle(c) { return "After " + c.minutes + " min idle"; }
  function sumMediaOn() { return "When media starts playing"; }
  function sumMediaOff() { return "When media pauses"; }
  function sumMediaWhile() { return "While media is playing"; }
  function sumWorkspace() { return "When the workspace changes"; }
  function sumWindow(c) { return c.app ? "When " + c.app + " opens" : "When a window opens"; }
  function sumAudio() { return "When the audio output changes"; }
  function sumBatteryIn() { return "When the charger is plugged in"; }
  function sumBatteryOut() { return "When the charger is unplugged"; }
  function sumBatteryLevel(c) { return "When the battery reaches " + c.percent + "%"; }

  // ---- actions ----
  function runNotify(c, ctx, reply) {
    const title = String(c.title ?? "").trim();
    if (!title) { reply({ error: "Title is required" }); return; }
    const args = ["notify-send", "-a", "irori"];
    if (c.urgency === "critical") args.push("-u", "critical");
    const icon = String(c.icon ?? "").trim();
    if (icon) args.push("-i", icon);
    args.push("--", title, String(c.body ?? ""));
    Quickshell.execDetached(args);
    reply({ text: "Notification sent" });
  }
  function runCommand(c, ctx, reply) {
    const cmd = String(c.command ?? "").trim();
    if (!cmd) { reply({ error: "The command is empty" }); return; }
    Quickshell.execDetached(["sh", "-c", cmd]);
    reply({ text: "Command started" });
  }
  function runDnd(c, ctx, reply) {
    Notifications.setDnd(!!c.on);
    reply({ text: c.on ? "Do Not Disturb on" : "Do Not Disturb off" });
  }
  function runNightLight(c, ctx, reply) {
    Controls.night = !!c.on;
    reply({ text: c.on ? "Night light on" : "Night light off" });
  }
  function runWifi(c, ctx, reply) {
    Controls.setWifi(!!c.on);
    reply({ text: c.on ? "Wi‑Fi on" : "Wi‑Fi off" });
  }
  function runBluetooth(c, ctx, reply) {
    if (!Controls.bt) { reply({ error: "No Bluetooth adapter" }); return; }
    Controls.setBt(!!c.on);
    reply({ text: c.on ? "Bluetooth on" : "Bluetooth off" });
  }
  function runVolume(c, ctx, reply) {
    if (!Audio.ready) { reply({ error: "No audio output" }); return; }
    const p = Math.max(0, Math.min(100, Number(c.percent)));
    Audio.setVolume(p);
    reply({ text: "Volume " + p + "%" });
  }
  function runMute(c, ctx, reply) {
    if (!Audio.ready) { reply({ error: "No audio output" }); return; }
    Audio.setMuted(!!c.muted);
    reply({ text: c.muted ? "Output muted" : "Output unmuted" });
  }
  function runMicMute(c, ctx, reply) {
    if (!Audio.source?.audio) { reply({ error: "No audio input" }); return; }
    const muted = !!c.muted;
    Audio.setMic(!muted);
    reply({ text: muted ? "Microphone muted" : "Microphone unmuted" });
  }
  function runAudioOutput(c, ctx, reply) {
    const q = String(c.device ?? "").trim();
    if (!q) { reply({ error: "Device is required" }); return; }
    const n = Audio.find(Audio.outputs, q);
    if (!n) { reply({ error: "No matching audio output" }); return; }
    Audio.setOutput(n);
    reply({ text: "Audio output: " + Audio.label(n) });
  }
  function runBrightness(c, ctx, reply) {
    if (Controls.brightness < 0) { reply({ error: "No backlight on this machine" }); return; }
    const p = Math.max(1, Math.min(100, Number(c.percent)));
    Controls.setBrightness(p);
    reply({ text: "Brightness " + p + "%" });
  }
  function runLowBattery(c, ctx, reply) {
    const on = ctx.phase === "on" ? true : !!c.on;
    LowBattery.setOn(on, on ? "auto" : "manual");
    reply({ text: on ? "Low battery mode on" : "Low battery mode off" });
  }
  function runOffLowBattery(c, ctx, reply) {
    LowBattery.setOn(false, "manual");
    reply({ text: "Low battery mode off" });
  }
  function runStayAwake(c, ctx, reply) {
    if (ctx.phase === "on") {
      Controls.setAwakeHold(ctx.token, true);
      reply({ text: "Staying awake" });
      return;
    }
    Controls.awake = !!c.on;
    reply({ text: c.on ? "Staying awake" : "Sleep allowed" });
  }
  function runOffStayAwake(c, ctx, reply) {
    Controls.setAwakeHold(ctx.token, false);
    reply({ text: "Sleep allowed" });
  }
  function runMedia(c, ctx, reply) {
    const p = Media.player;
    if (!p) { reply({ error: "No media player is running" }); return; }
    const a = String(c.action ?? "toggle");
    if (a === "play") p.play();
    else if (a === "pause") p.pause();
    else if (a === "toggle") p.togglePlaying();
    else if (a === "next") p.next();
    else if (a === "previous") p.previous();
    else { reply({ error: "Unknown media action" }); return; }
    reply({ text: "Media: " + a });
  }
  function runWorkspace(c, ctx, reply) {
    const ws = String(c.workspace ?? "").trim();
    if (!ws) { reply({ error: "Workspace is required" }); return; }
    Hypr.workspace(ws);
    reply({ text: "Workspace " + ws });
  }
  function runWait(c, ctx, reply) {
    const sec = Math.max(1, Math.min(300, Number(c.seconds) || 1));
    waitTimer.createObject(root, { seconds: sec, done: reply });
  }
  function runLock(c, ctx, reply) {
    Quickshell.execDetached(["hyprlock"]);
    reply({ text: "Locked" });
  }

  readonly property var triggers: [
    {
      key: "irori.time", name: "time", plugin: "irori", title: "At a time",
      description: "Runs at a time of day, on the days you choose.",
      fields: norm([
        f("at", "Time", "time", "09:00", { hint: "24-hour time" }),
        f("days", "Repeat", "choice", "everyday", { options: [["Every day", "everyday"], ["Weekdays", "weekdays"], ["Weekends", "weekends"]] })
      ]),
      summary: sumTime, component: timeTrigger
    },
    {
      key: "irori.startup", name: "startup", plugin: "irori", title: "When irori starts",
      description: "Runs once after irori starts.",
      fields: norm([]), summary: sumStartup, component: startupTrigger
    },
    {
      key: "irori.monitor_connected", name: "monitor_connected", plugin: "irori", title: "Monitor connects",
      description: "Runs when a display connects, from any monitor or one you pick.",
      fields: norm([
        f("monitor", "Monitor", "choice", "", { source: "monitors" })
      ]),
      summary: sumMonitorOn, component: monitorConnected
    },
    {
      key: "irori.monitor_disconnected", name: "monitor_disconnected", plugin: "irori", title: "Monitor disconnects",
      description: "Runs when a display disconnects, from any monitor or one you pick.",
      fields: norm([
        f("monitor", "Monitor", "choice", "", { source: "monitors" })
      ]),
      summary: sumMonitorOff, component: monitorDisconnected
    },
    {
      key: "irori.notification", name: "notification", plugin: "irori", title: "Notification arrives",
      description: "Runs when a notification arrives, from any app or one you name.",
      fields: norm([
        f("app", "From app", "text", "", { placeholder: "Any app", hint: "Part of the app name" })
      ]),
      summary: sumNotification, component: notificationTrigger
    },
    {
      key: "irori.network_connected", name: "network_connected", plugin: "irori", title: "Network connects",
      description: "Runs when the network connects (Wi‑Fi or wired), from any network or one you name.",
      fields: norm([
        f("network", "Network", "text", "", { placeholder: "Any network", hint: "Part of the Wi‑Fi name or Wired" })
      ]),
      summary: sumNetworkUp, component: networkConnected
    },
    {
      key: "irori.network_disconnected", name: "network_disconnected", plugin: "irori", title: "Network disconnects",
      description: "Runs when the network disconnects, from any network or one you name.",
      fields: norm([
        f("network", "Network", "text", "", { placeholder: "Any network", hint: "Part of the Wi‑Fi name or Wired" })
      ]),
      summary: sumNetworkDown, component: networkDisconnected
    },
    {
      key: "irori.bluetooth_connected", name: "bluetooth_connected", plugin: "irori", title: "Bluetooth device connects",
      description: "Runs when a Bluetooth device connects, from any device or one you name.",
      fields: norm([
        f("device", "Device", "text", "", { placeholder: "Any device", hint: "Part of the device name or address" })
      ]),
      summary: sumBluetoothOn, component: bluetoothConnected
    },
    {
      key: "irori.bluetooth_disconnected", name: "bluetooth_disconnected", plugin: "irori", title: "Bluetooth device disconnects",
      description: "Runs when a Bluetooth device disconnects, from any device or one you name.",
      fields: norm([
        f("device", "Device", "text", "", { placeholder: "Any device", hint: "Part of the device name or address" })
      ]),
      summary: sumBluetoothOff, component: bluetoothDisconnected
    },
    {
      key: "irori.idle", name: "idle", plugin: "irori", title: "Idle for",
      description: "Runs after no input for the time you set.",
      fields: norm([
        f("minutes", "Idle for", "number", 15, { min: 1, max: 240, step: 1, unit: "min" })
      ]),
      summary: sumIdle, component: idleTrigger
    },
    {
      key: "irori.media_playing", name: "media_playing", plugin: "irori", title: "Media starts playing",
      description: "Runs when the media player starts playing.",
      fields: norm([]), summary: sumMediaOn, component: mediaPlaying
    },
    {
      key: "irori.media_paused", name: "media_paused", plugin: "irori", title: "Media pauses",
      description: "Runs when the media player pauses or stops.",
      fields: norm([]), summary: sumMediaOff, component: mediaPaused
    },
    {
      key: "irori.media_playing_state", name: "media_playing_state", plugin: "irori", title: "While media is playing",
      description: "Runs while the media player is playing; the actions end when it pauses or stops.",
      fields: norm([]), summary: sumMediaWhile, component: mediaPlayingState, state: true
    },
    {
      key: "irori.workspace_changed", name: "workspace_changed", plugin: "irori", title: "Workspace changes",
      description: "Runs when the focused workspace changes.",
      fields: norm([]), summary: sumWorkspace, component: workspaceChanged
    },
    {
      key: "irori.window_opened", name: "window_opened", plugin: "irori", title: "Window opens",
      description: "Runs when a new window opens; optionally only for an app or title.",
      fields: norm([
        f("app", "App or title", "text", "", { placeholder: "Any window", hint: "Part of the class or title" })
      ]),
      summary: sumWindow, component: windowOpened
    },
    {
      key: "irori.audio_output_changed", name: "audio_output_changed", plugin: "irori", title: "Audio output changes",
      description: "Runs when the default sound output changes.",
      fields: norm([]), summary: sumAudio, component: audioOutputChanged
    },
    {
      key: "irori.battery_plugged", name: "battery_plugged", plugin: "irori", title: "Charger plugged in",
      description: "Runs when the charger is plugged in.",
      fields: norm([]), summary: sumBatteryIn, component: batteryPlugged
    },
    {
      key: "irori.battery_unplugged", name: "battery_unplugged", plugin: "irori", title: "Charger unplugged",
      description: "Runs when the charger is unplugged.",
      fields: norm([]), summary: sumBatteryOut, component: batteryUnplugged
    },
    {
      key: "irori.battery_level", name: "battery_level", plugin: "irori", title: "Battery reaches",
      description: "Runs when the battery falls to a level or below.",
      fields: norm([
        f("percent", "At or below", "number", 20, { min: 1, max: 100, step: 5, unit: "%" }),
        f("onBattery", "On battery power only", "switch", false, { hint: "Skip while the charger is plugged in" }),
        f("atStart", "Also when already low at start", "switch", false, { hint: "Run once when irori starts or the rule changes" })
      ]),
      summary: sumBatteryLevel, component: batteryLevel
    }
  ]

  readonly property var actions: [
    {
      key: "irori.notify", name: "notify", plugin: "irori", title: "Show a notification",
      description: "Shows a desktop notification.",
      fields: norm([
        f("title", "Title", "text", "irori", { required: true }),
        f("body", "Body", "text", "", { hint: "Optional" }),
        f("urgency", "Urgency", "choice", "normal", { options: [["Normal", "normal"], ["Critical", "critical"]] }),
        f("icon", "Icon", "text", "", { hint: "Icon name, e.g. battery-caution" })
      ]),
      run: runNotify
    },
    {
      key: "irori.command", name: "command", plugin: "irori", title: "Run a command",
      description: "Runs a shell command in the background.",
      fields: norm([
        f("command", "Command", "text", "", { required: true, mono: true, placeholder: "command" })
      ]),
      run: runCommand
    },
    {
      key: "irori.dnd", name: "dnd", plugin: "irori", title: "Do Not Disturb",
      description: "Turns Do Not Disturb on or off.",
      fields: norm([f("on", "On", "switch", true)]),
      run: runDnd
    },
    {
      key: "irori.night_light", name: "night_light", plugin: "irori", title: "Night light",
      description: "Turns the night light on or off.",
      fields: norm([f("on", "On", "switch", true)]),
      run: runNightLight
    },
    {
      key: "irori.wifi", name: "wifi", plugin: "irori", title: "Wi‑Fi",
      description: "Turns Wi‑Fi on or off.",
      fields: norm([f("on", "On", "switch", true)]),
      run: runWifi
    },
    {
      key: "irori.bluetooth", name: "bluetooth", plugin: "irori", title: "Bluetooth",
      description: "Turns Bluetooth on or off.",
      fields: norm([f("on", "On", "switch", true)]),
      run: runBluetooth
    },
    {
      key: "irori.volume", name: "volume", plugin: "irori", title: "Set volume",
      description: "Sets the output volume.",
      fields: norm([f("percent", "Volume", "number", 50, { min: 0, max: 100, step: 5, unit: "%" })]),
      run: runVolume
    },
    {
      key: "irori.mute", name: "mute", plugin: "irori", title: "Mute output",
      description: "Mutes or unmutes the sound output.",
      fields: norm([f("muted", "Muted", "switch", true)]),
      run: runMute
    },
    {
      key: "irori.mic_mute", name: "mic_mute", plugin: "irori", title: "Mute microphone",
      description: "Mutes or unmutes the microphone.",
      fields: norm([f("muted", "Muted", "switch", true)]),
      run: runMicMute
    },
    {
      key: "irori.audio_output", name: "audio_output", plugin: "irori", title: "Set audio output",
      description: "Switches the default sound output to a device you name.",
      fields: norm([
        f("device", "Device", "text", "", { required: true, placeholder: "HDMI / DisplayPort", hint: "Part of the device name or its id" })
      ]),
      run: runAudioOutput
    },
    {
      key: "irori.brightness", name: "brightness", plugin: "irori", title: "Set brightness",
      description: "Sets the screen backlight.",
      fields: norm([f("percent", "Brightness", "number", 50, { min: 1, max: 100, step: 5, unit: "%" })]),
      run: runBrightness
    },
    {
      key: "irori.low_battery", name: "low_battery", plugin: "irori", title: "Low battery mode",
      description: "Turns low battery mode on or off.",
      fields: norm([f("on", "On", "switch", true)]),
      whileFields: norm([]),
      run: runLowBattery, runOff: runOffLowBattery
    },
    {
      key: "irori.stay_awake", name: "stay_awake", plugin: "irori", title: "Stay awake",
      description: "Turns staying awake on or off (in a While rule: keeps it on until the condition ends).",
      fields: norm([f("on", "On", "switch", true)]),
      whileFields: norm([]),
      run: runStayAwake, runOff: runOffStayAwake
    },
    {
      key: "irori.media", name: "media", plugin: "irori", title: "Control media",
      description: "Plays, pauses or skips in the current media player.",
      fields: norm([
        f("action", "Action", "choice", "toggle", {
          options: [["Play", "play"], ["Pause", "pause"], ["Toggle", "toggle"], ["Next", "next"], ["Previous", "previous"]]
        })
      ]),
      run: runMedia
    },
    {
      key: "irori.workspace", name: "workspace", plugin: "irori", title: "Switch workspace",
      description: "Switches the focused monitor to a workspace.",
      fields: norm([f("workspace", "Workspace", "text", "", { required: true, mono: true, placeholder: "1" })]),
      run: runWorkspace
    },
    {
      key: "irori.wait", name: "wait", plugin: "irori", title: "Wait",
      description: "Waits before running the next action.",
      fields: norm([f("seconds", "Seconds", "number", 5, { min: 1, max: 300, step: 1, unit: "s" })]),
      run: runWait
    },
    {
      key: "irori.lock", name: "lock", plugin: "irori", title: "Lock the screen",
      description: "Locks the screen with hyprlock.",
      fields: norm([]),
      run: runLock
    }
  ]

  // Wait: one single-shot Timer per run, replying when it ends (Automation.runAction waits for reply).
  Component {
    id: waitTimer
    Timer {
      id: timer
      property int seconds: 1
      property var done: null
      interval: Math.max(1, timer.seconds * 1000)
      repeat: false
      onTriggered: {
        const s = timer.seconds, d = timer.done;
        timer.destroy();
        if (d) d({ text: "Waited " + s + " s" });
      }
      Component.onCompleted: start()
    }
  }

  // One Component per built-in trigger; the host creates it with { config, api }.
  Component { id: timeTrigger; TimeTrigger {} }
  Component { id: startupTrigger; StartupTrigger {} }
  Component { id: monitorConnected; MonitorTrigger { wantConnected: true } }
  Component { id: monitorDisconnected; MonitorTrigger { wantConnected: false } }
  Component { id: notificationTrigger; NotificationTrigger {} }
  Component { id: networkConnected; NetworkTrigger { want: true } }
  Component { id: networkDisconnected; NetworkTrigger { want: false } }
  Component { id: bluetoothConnected; BluetoothTrigger { wantConnected: true } }
  Component { id: bluetoothDisconnected; BluetoothTrigger { wantConnected: false } }
  Component { id: idleTrigger; IdleTrigger {} }
  Component { id: mediaPlaying; MediaTrigger { want: true } }
  Component { id: mediaPaused; MediaTrigger { want: false } }
  Component { id: mediaPlayingState; MediaStateTrigger {} }
  Component { id: workspaceChanged; WorkspaceTrigger {} }
  Component { id: windowOpened; WindowTrigger {} }
  Component { id: audioOutputChanged; AudioOutputTrigger {} }
  Component { id: batteryPlugged; BatteryTrigger { wantPlugged: true } }
  Component { id: batteryUnplugged; BatteryTrigger { wantPlugged: false } }
  Component { id: batteryLevel; BatteryLevelTrigger {} }
}
