pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

// Calendar events from a Notion database (POST /v1/databases/{id}/query) via curl.
// Token: ~/.config/qs/notion-token if present (agenix / sops target), else libsecret
// (`secret-tool lookup service qs-notion`). It never sits in the settings JSON or a command line.
// Results are cached in ~/.cache/irori/calendar.json, which is what the calendar shows (works offline).
Singleton {
  id: root

  readonly property string home: Quickshell.env("HOME")
  readonly property string tokenFile: home + "/.config/qs/notion-token"
  readonly property string cacheFile: Config.cacheDir + "/calendar.json"
  readonly property var intervals: ({ "1 min": 60, "5 min": 300, "15 min": 900, "1 h": 3600 })

  property bool hasToken: false
  property string status: ""     // "", "ok", "error: …"
  readonly property bool connected: status === "ok"

  // Settings (no secrets) live in Config (~/.config/irori/settings.json).
  readonly property var settings: ({ dbId: Config.s.calDb, dateProp: Config.s.calDateProp, titleProp: Config.s.calTitleProp, interval: Config.s.calInterval })
  readonly property var cfg: settings
  function configure(c) {
    Config.s.calDb = c.dbId;
    Config.s.calDateProp = c.dateProp;
    Config.s.calTitleProp = c.titleProp;
    Config.set("calInterval", c.interval);
  }

  // { "yyyy-MM-dd": [{ t: "19:00" | "All day", title }] }, sorted by time.
  readonly property var events: {
    let rows = [];
    try { rows = JSON.parse(cache.text() || "[]"); } catch (_) {}
    const out = {};
    for (const r of rows) {
      if (!r.start) continue;
      const allDay = r.start.length <= 10;
      const d = allDay ? null : new Date(r.start);
      const key = allDay ? r.start : Qt.formatDate(d, "yyyy-MM-dd");
      (out[key] = out[key] ?? []).push({ t: allDay ? "All day" : Qt.formatTime(d, "HH:mm"), title: r.title || "Untitled" });
    }
    for (const k in out) out[k].sort((a, b) => a.t === "All day" ? -1 : b.t === "All day" ? 1 : a.t.localeCompare(b.t));
    return out;
  }
  FileView { id: cache; path: root.cacheFile; watchChanges: true; printErrors: false; onFileChanged: reload() }

  // Shared shell prelude: $T = typed token, else the token file, else libsecret.
  readonly property string tokenSh: `
    T=\${T:-$(cat "$TOKEN_FILE" 2>/dev/null || secret-tool lookup service qs-notion 2>/dev/null)}
    [ -n "$T" ] || { echo "error: no token"; exit 3; }
    hdr() { printf 'Authorization: Bearer %s\\nNotion-Version: 2022-06-28\\nContent-Type: application/json\\n' "$T"; }
  `
  function env(extra) {
    return Object.assign({ TOKEN_FILE: tokenFile, DB: cfg.dbId, DATEPROP: cfg.dateProp, TITLEPROP: cfg.titleProp }, extra ?? {});
  }

  // GET the database: proves the token and that the integration is connected to it.
  function test(token) {
    tester.environment = env({ T: token ?? "" });
    tester.running = true;
  }
  Process {
    id: tester
    command: ["sh", "-c", root.tokenSh + `
      code=$(hdr | curl -s -o /dev/null -w '%{http_code}' -H @- "https://api.notion.com/v1/databases/$DB")
      [ "$code" = 200 ] && echo ok || echo "error: HTTP $code"
    `]
    stdout: SplitParser { onRead: line => root.status = line }
  }

  // ponytail: one page (100 rows) from a month back to three months ahead; months outside
  // that window show no dots. Paginate with next_cursor / query per month if that's too narrow.
  function sync() {
    if (!cfg.dbId || syncer.running) return;
    const now = new Date();
    syncer.environment = env({
      FROM: Qt.formatDate(new Date(now.getFullYear(), now.getMonth() - 1, 1), "yyyy-MM-dd"),
      TO: Qt.formatDate(new Date(now.getFullYear(), now.getMonth() + 3, 1), "yyyy-MM-dd"),
      CACHE: cacheFile
    });
    syncer.running = true;
  }
  Process {
    id: syncer
    command: ["sh", "-c", root.tokenSh + `
      body=$(jq -n --arg p "$DATEPROP" --arg a "$FROM" --arg b "$TO" \\
        '{page_size: 100, filter: {and: [{property: $p, date: {on_or_after: $a}}, {property: $p, date: {before: $b}}]}}')
      tmp=$(mktemp)
      code=$(hdr | curl -s -o "$tmp" -w '%{http_code}' -H @- -d "$body" "https://api.notion.com/v1/databases/$DB/query")
      if [ "$code" != 200 ]; then rm -f "$tmp"; echo "error: HTTP $code"; exit 4; fi
      mkdir -p "$(dirname "$CACHE")"
      jq --arg d "$DATEPROP" --arg t "$TITLEPROP" \\
        '[.results[] | {start: .properties[$d].date.start, title: ([.properties[$t].title[]?.plain_text] | join(""))}]' \\
        "$tmp" > "$CACHE.new" && mv "$CACHE.new" "$CACHE"
      rm -f "$tmp"
      echo ok
    `]
    stdout: SplitParser { onRead: line => root.status = line }
  }

  // Store a newly typed token in libsecret (stdin, not argv), then sync. Without a running secret
  // service (no gnome-keyring / KeePassXC, as on the laptops) `secret-tool store` fails: the token then
  // goes to the token file (mode 600), which is read first anyway.
  function saveToken(token) {
    saver.environment = { T: token, TOKEN_FILE: tokenFile };
    saver.running = true;
  }
  Process {
    id: saver
    command: ["sh", "-c", `
      printf %s "$T" | secret-tool store --label="Quickshell Notion calendar" service qs-notion 2>/dev/null && exit 0
      umask 077; mkdir -p "$(dirname "$TOKEN_FILE")" && printf %s "$T" > "$TOKEN_FILE.new" && mv "$TOKEN_FILE.new" "$TOKEN_FILE"
    `]
    onExited: code => {
      if (code !== 0) { root.status = "error: could not save token"; return; }
      root.hasToken = true;
      root.sync();
    }
  }

  Process {
    id: probe
    running: true
    environment: ({ TOKEN_FILE: root.tokenFile })
    command: ["sh", "-c", '[ -s "$TOKEN_FILE" ] || secret-tool lookup service qs-notion >/dev/null 2>&1']
    onExited: code => { root.hasToken = code === 0; root.sync(); }
  }

  // Low battery mode can pause the timer; the calendar then syncs when it opens (popups/Calendar.qml).
  Timer {
    running: root.cfg.dbId !== "" && !LowBattery.pauseSync
    repeat: true
    interval: (root.intervals[root.cfg.interval] ?? 300) * 1000
    onTriggered: root.sync()
  }
}
