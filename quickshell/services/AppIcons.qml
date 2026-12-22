pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Icon files of the installed apps for the launcher: { "<Icon= name>": "file:///..." }, missing names left out.
// scripts/irori-app-icons looks them up once at startup and again when the app list changes, never on the UI thread.
Singleton {
  id: root
  property var urls: ({})
  readonly property string names: [...new Set([...DesktopEntries.applications.values].map(a => a.icon).filter(n => n && !n.startsWith("/")))].sort().join("\n")

  function url(icon) { return icon.startsWith("/") ? file(icon) : urls[icon] ?? ""; }
  function file(path) { return "file://" + path.split("/").map(encodeURIComponent).join("/"); }

  onNamesChanged: settle.restart()
  Component.onCompleted: settle.restart()
  Timer { id: settle; interval: 500; onTriggered: { find.running = false; find.running = root.names !== ""; } }   // entries arrive in bursts
  Process {
    id: find
    command: [Quickshell.shellDir + "/scripts/irori-app-icons", root.names]
    stdout: StdioCollector {
      onStreamFinished: {
        const m = {};
        for (const line of text.split("\n")) {
          const i = line.indexOf("\t");
          if (i > 0) m[line.slice(0, i)] = root.file(line.slice(i + 1));
        }
        root.urls = m;
      }
    }
  }
}
