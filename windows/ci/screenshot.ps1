# CI: starts irori in the runner's desktop session and takes pictures of the whole screen.
param([Parameter(Mandatory)][string]$Quickshell, [Parameter(Mandatory)][string]$Out)
$ErrorActionPreference = "Stop"
New-Item -ItemType Directory -Force $Out | Out-Null
Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition @'
using System; using System.Collections.Generic; using System.Runtime.InteropServices; using System.Text;
public static class Win {
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] public struct DEVMODE {
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string name; public short spec, driver, size, extra; public int fields;
    public int x, y, orient, fixedOut; public short color, duplex, yres, tt, collate;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string form; public short logpix; public int bpp, w, h, flags, freq;
    public int a, b, c, d, e, f, g, i; }
  delegate bool Enum(IntPtr h, IntPtr l);
  [DllImport("user32")] static extern bool EnumWindows(Enum f, IntPtr l);
  [DllImport("user32")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32")] static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  [DllImport("user32", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32")] public static extern bool SetProcessDPIAware();
  [DllImport("user32")] public static extern int GetSystemMetrics(int i);
  [DllImport("user32")] public static extern void mouse_event(uint f, int x, int y, uint d, IntPtr e);
  [DllImport("user32", CharSet = CharSet.Unicode)] static extern bool EnumDisplaySettings(string d, int n, ref DEVMODE m);
  [DllImport("user32", CharSet = CharSet.Unicode)] static extern int ChangeDisplaySettings(ref DEVMODE m, int f);
  [DllImport("user32", CharSet = CharSet.Unicode)] static extern IntPtr FindWindow(string c, string t);
  [DllImport("user32")] static extern bool ShowWindow(IntPtr h, int n);
  public static bool Hide(string cls, string title) { var h = FindWindow(cls, title); return h != IntPtr.Zero && ShowWindow(h, 0); }
  [DllImport("user32")] static extern IntPtr GetForegroundWindow();
  [DllImport("user32")] static extern bool IsZoomed(IntPtr h);
  public static string Front() { var h = GetForegroundWindow(); var t = new StringBuilder(200); GetWindowText(h, t, 200); return t + (IsZoomed(h) ? " (maximized)" : ""); }
  public static int Resize(int w, int h) { var m = new DEVMODE(); m.size = (short)Marshal.SizeOf(m); EnumDisplaySettings(null, -1, ref m); m.w = w; m.h = h; m.fields = 0x180000; return ChangeDisplaySettings(ref m, 0); }
  public static void Move(int x, int y) { mouse_event(0x8001, x * 65535 / (GetSystemMetrics(0) - 1), y * 65535 / (GetSystemMetrics(1) - 1), 0, IntPtr.Zero); }
  public static void Click(int x, int y) { Move(x, y); mouse_event(2, 0, 0, 0, IntPtr.Zero); mouse_event(4, 0, 0, 0, IntPtr.Zero); }
  public static void Drag(int x, int y, int x2, int y2) { Move(x, y); System.Threading.Thread.Sleep(200); mouse_event(2, 0, 0, 0, IntPtr.Zero);
    for (int i = 1; i <= 20; i++) { Move(x + (x2 - x) * i / 20, y + (y2 - y) * i / 20); System.Threading.Thread.Sleep(20); } System.Threading.Thread.Sleep(200); mouse_event(4, 0, 0, 0, IntPtr.Zero); }
  public static void Right(int x, int y) { Move(x, y); mouse_event(8, 0, 0, 0, IntPtr.Zero); mouse_event(16, 0, 0, 0, IntPtr.Zero); }
  public static List<string> Windows(uint pid) { var l = new List<string>(); EnumWindows((h, _) => { uint p; GetWindowThreadProcessId(h, out p); RECT r; GetWindowRect(h, out r);
    if (IsWindowVisible(h) && p == pid && r.R > r.L && r.B > r.T) { var t = new StringBuilder(200); var c = new StringBuilder(200); GetWindowText(h, t, 200); GetClassName(h, c, 200);
      l.Add(p + " " + r.L + "," + r.T + " " + (r.R - r.L) + "x" + (r.B - r.T) + " [" + c + "] " + t); } return true; }, IntPtr.Zero); return l; }
}
'@
[void][Win]::SetProcessDPIAware()
[void][Win]::Resize(1920, 1080)
"screen $([Win]::GetSystemMetrics(0))x$([Win]::GetSystemMetrics(1))"
function Shot($name) {
  $b = New-Object Drawing.Bitmap ([Win]::GetSystemMetrics(0)), ([Win]::GetSystemMetrics(1))
  [Drawing.Graphics]::FromImage($b).CopyFromScreen(0, 0, 0, 0, $b.Size)
  $b.Save("$Out\$name.png")
  if ($true) {
    $e = New-Object Drawing.Imaging.EncoderParameters 1
    $e.Param[0] = New-Object Drawing.Imaging.EncoderParameter ([Drawing.Imaging.Encoder]::Quality), ([long]90)
    $m = New-Object IO.MemoryStream
    $b.Save($m, ([Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object MimeType -eq image/jpeg), $e)
    $x = [Convert]::ToBase64String($m.ToArray())
    for ($i = 0; $i -lt $x.Length; $i += 8000) { Write-Host "IMG $name $($x.Substring($i, [math]::Min(8000, $x.Length - $i)))" }
  }
}
# The runner's own windows: an empty desktop shows the islands without hover.
[void][Win]::Hide("CASCADIA_HOSTING_WINDOW_CLASS", [NullString]::Value); [void][Win]::Hide("#32770", "System Properties")
Start-Sleep 1

# Only Windows' own folders on PATH: a runner has sh, a PC doesn't.
$env:PATH = "$env:SystemRoot\System32;$env:SystemRoot;$env:SystemRoot\System32\WindowsPowerShell\v1.0"
function Start-Irori {
  $t = [Diagnostics.Stopwatch]::StartNew()
  & "$PSScriptRoot\..\irori.ps1" -Quickshell $Quickshell
  $copied = $t.ElapsedMilliseconds
  while (-not ($q = Get-Process qsw -ErrorAction SilentlyContinue | Select-Object -First 1)) { if ($t.Elapsed.TotalSeconds -gt 30) { throw "qsw.exe did not start" }; Start-Sleep -Milliseconds 20 }
  while (-not ([Win]::Windows($q.Id)).Count) { if ($t.Elapsed.TotalSeconds -gt 60 -or $q.HasExited) { throw "irori showed no window" }; Start-Sleep -Milliseconds 20 }
  Write-Host "copying the files: $copied ms, then the first window after $($t.ElapsedMilliseconds - $copied) ms"
  $q
}
$p = Start-Irori; Stop-Process $p; Start-Sleep 1
$p = Start-Irori
Start-Sleep 6
"irori's windows:"; [Win]::Windows($p.Id)
Shot "1-bar"
foreach ($n in "a", "b") { Set-Content "$env:TEMP\irori-$n.txt" $n; Start-Process notepad "$env:TEMP\irori-$n.txt"; Start-Sleep 2 }
[Win]::Move(960, 700); Start-Sleep 2; Shot "2-windows"; "front: $([Win]::Front())"
[Win]::Move(960, 0); Start-Sleep 1; Shot "3-hover"
[Win]::Click(170, 14); Start-Sleep 1; "after a click on the first window's icon: $([Win]::Front())"; Shot "4-window"
[Win]::Click(317, 14); Start-Sleep 1; "after maximize: $([Win]::Front())"
[Win]::Click(317, 14); Start-Sleep 1; "after maximize again: $([Win]::Front())"
[Win]::Click(50, 14); Start-Sleep 2; "after a click on workspace 2: $([Win]::Front())"; Shot "5-workspace"
[Win]::Click(22, 14); Start-Sleep 2; "back on workspace 1: $([Win]::Front())"
[Win]::Click(341, 14); Start-Sleep 1; "after close: $([Win]::Front())"
[Win]::Click(1780, 14); Start-Sleep 1; Shot "6-right"
[Win]::Move(960, 700); Start-Sleep 2
# Desktop widgets: add the first one (Calendar), close Notepad, turn its page to next month.
function Ipc($call) { cmd /c "`"$Quickshell\qs.exe`" -c irori ipc call $call 2>&1" }
Ipc "widgets edit HyperVMonitor"; Start-Sleep 1
[Win]::Click(690, 113); Start-Sleep 1; Shot "7-widgets-edit"
Ipc "widgets done"; Ipc "widgets status"; Get-Process notepad | Stop-Process; Start-Sleep 1
[Win]::Click(361, 299); Start-Sleep 1; Shot "8-widgets"
# A plugin: the sample one and its panel.
Copy-Item -Recurse "$PSScriptRoot\..\..\examples\plugins\pomodoro" "$env:USERPROFILE\.config\irori\plugins"
Ipc "plugins rescan"; Start-Sleep 1; Ipc "plugins enable pomodoro"; Start-Sleep 1; Ipc "plugins toggle pomodoro/Timer"; Start-Sleep 1; Shot "9-plugin"
[Win]::Move(960, 700); Start-Sleep 5
$p.Refresh(); $c = $p.TotalProcessorTime; Start-Sleep 10; $p.Refresh()
"memory: working set $([int]($p.WorkingSet64 / 1MB)) MB, private $([int]($p.PrivateMemorySize64 / 1MB)) MB; idle CPU $([math]::Round(($p.TotalProcessorTime - $c).TotalMilliseconds / 100, 2))% of one core; exited: $($p.HasExited)"
cmd /c "`"$Quickshell\qs.exe`" -c irori log --no-color > `"$Out\log.txt`" 2>&1"
$log = Get-Content "$Out\log.txt"
$log | Where-Object { $_ -notmatch "^ *DEBUG" }
Stop-Process $p
if (-not ($log -match "Configuration Loaded")) { throw "irori did not load" }
