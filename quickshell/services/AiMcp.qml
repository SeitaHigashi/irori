import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.services

// MCP server for the AI tool registry (services/AiTools.qml): a Unix socket at $XDG_RUNTIME_DIR/irori/tools.sock that
// speaks MCP (JSON-RPC, one message per line: initialize, ping, tools/list, tools/call) so an outside AI client can use
// irori's tools. Off unless Settings > AI tools > "MCP server" is on. Clients are stdio programs, so they connect through
// a bridge: `socat STDIO UNIX-CONNECT:$XDG_RUNTIME_DIR/irori/tools.sock`. Only the owner can reach the socket (the folder is
// 0700). The same rules as every caller apply: a tool set to "ask" shows the confirm card (a client's `confirmed` is not
// taken), "off" tools are neither listed nor run. Nothing runs while it is off or when no client is connected.
Scope {
  id: root
  readonly property bool want: Config.s.aiMcp === true
  readonly property string dir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/irori"
  readonly property string path: dir + "/tools.sock"
  property bool dirReady: false
  readonly property var versions: ["2025-06-18", "2025-03-26", "2024-11-05"]

  // the socket's folder first: 0700, so the socket is the owner's alone whatever the umask is
  Process {
    running: root.want && !root.dirReady
    command: ["mkdir", "-p", "-m", "700", root.dir]
    onExited: (code) => { if (code === 0) root.dirReady = true; }
  }

  SocketServer {
    active: root.want && root.dirReady
    path: root.path
    handler: Socket {
      id: sock
      property string client: "MCP client"
      parser: SplitParser { onRead: line => root.handle(sock, line) }
    }
  }

  function send(sock, msg) {
    if (!sock.connected) return;
    sock.write(JSON.stringify(Object.assign({ jsonrpc: "2.0" }, msg)) + "\n");
    sock.flush();
  }
  function fail(sock, id, code, message) { send(sock, { id: id, error: { code: code, message: message } }); }

  function handle(sock, line) {
    if (!line.trim()) return;
    let m = null;
    try { m = JSON.parse(line); } catch (e) { fail(sock, null, -32700, "Parse error"); return; }
    if (!m || typeof m.method !== "string") { if (m && m.id !== undefined) fail(sock, m.id, -32600, "Invalid request"); return; }
    if (m.id === undefined || m.id === null) return;   // a notification (notifications/initialized, cancelled): no reply
    const p = m.params ?? {};
    switch (m.method) {
    case "initialize":
      if (p.clientInfo?.name) sock.client = String(p.clientInfo.name).slice(0, 60);
      send(sock, { id: m.id, result: {
        protocolVersion: versions.includes(p.protocolVersion) ? p.protocolVersion : versions[0],
        capabilities: { tools: { listChanged: false } },
        serverInfo: { name: "irori", version: Version.version },
        instructions: "irori's desktop tools. A tool that changes something asks the user on screen first." } });
      break;
    case "ping": send(sock, { id: m.id, result: {} }); break;
    case "tools/list":
      send(sock, { id: m.id, result: { tools: AiTools.list({}).map(d => ({
        name: d.name, title: d.title, description: d.description, inputSchema: d.inputSchema, annotations: d.annotations })) } });
      break;
    case "tools/call":
      if (typeof p.name !== "string") { fail(sock, m.id, -32602, "name is required"); break; }
      // `confirmed` is never passed: the user answers on this screen, not the client
      AiTools.call(p.name, p.arguments ?? {}, { caller: sock.client }, r => {
        const text = r.error ?? r.text ?? (r.data !== undefined ? JSON.stringify(r.data) : "ok");
        send(sock, { id: m.id, result: { content: [{ type: "text", text: text }], isError: !r.ok } });
      });
      break;
    default: fail(sock, m.id, -32601, "Method not found: " + m.method);
    }
  }
}
