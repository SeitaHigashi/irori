# irori on Windows

Experimental. The bar runs on [nunreasonable/quickshell-windows](https://github.com/nunreasonable/quickshell-windows), an
unofficial port of Quickshell. The shell is the same `quickshell/` as on Linux, which knows nothing about Windows.

![irori's bar on Windows: workspaces, the window list, the center and right islands](../docs/media/windows.webp)

## Layout

| | |
|---|---|
| `quickshell/` | files that replace the shared one of the same path. `ci/windows.py` checks that they still offer everything the shell uses |
| `qml/` | modules the port doesn't have: `Quickshell.Networking` |
| `get-quickshell.ps1` | downloads the port and the fonts, with pinned checksums |
| `irori.ps1` | puts the two together in `%LOCALAPPDATA%\quickshell\irori` and starts it |
| `ci/screenshot.ps1` | what `.github/workflows/windows.yml` runs: pictures of the bar, clicks, startup time and memory |

## Try it

Use a virtual machine or Windows Sandbox. The port isn't signed, and Microsoft Defender may remove `qsw.exe`. Don't add an
exclusion for it on a PC you use. In PowerShell, from a copy of this repo:

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
windows\get-quickshell.ps1 -Out $env:TEMP\irori-qs
windows\irori.ps1 -Quickshell $env:TEMP\irori-qs
```

Nothing is installed. To stop it, end `qsw.exe` in Task Manager. To remove it, delete `%TEMP%\irori-qs`,
`%LOCALAPPDATA%\quickshell`, `%USERPROFILE%\.config\irori` and `%USERPROFILE%\.cache\irori`.

## Control Center

![The Control Center on Windows](../docs/media/windows-control-center.webp)

Night light and brightness go through Windows. Brightness shows on the first screen that can change it.

## Desktop widgets

![The calendar widget on the Windows desktop](../docs/media/windows-widgets.webp)

Right click an empty spot of an island → **Desktop widgets…**. Settings > Mouse & windows > "Desktop menu" stays off here: its
window lies above the desktop icons and the widgets, which then get no clicks.

## Not there yet

- Plugins (the scan uses `sh` and `jq`), so `irori.ps1` switches them off, and plugin widgets with them
- Lock, suspend, restart and shut down in the power menu, clipboard history, capture, the visualizer, choosing a wallpaper
- Wi-Fi page: only the connected network is listed
- Blur behind the islands, the IME indicator, keybinds
- A settings change is lost, without a message in irori, when another program holds `settings.json` at that moment: Quickshell
  reports a failed atomic save as saved (`FileView`, in the original too)
- "Show desktop" (Win+D) hides the desktop widgets too
