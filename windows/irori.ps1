# Runs irori on Windows with nunreasonable/quickshell-windows.
#   windows\irori.ps1 -Quickshell C:\irori-quickshell     (the folder from get-quickshell.ps1)
# The shared shell (quickshell\) is copied to %LOCALAPPDATA%\quickshell\irori and windows\quickshell\ goes over it:
# a file there replaces the one of the same name. windows\qml\ holds modules the port doesn't have.
param(
  [Parameter(Mandatory)][string]$Quickshell,
  [switch]$Log   # keep the console and print the log
)
$ErrorActionPreference = "Stop"
$repo = Split-Path $PSScriptRoot
$shell = Join-Path $env:LOCALAPPDATA "quickshell\irori"

# A second run replaces the first.
$Quickshell = (Resolve-Path $Quickshell).Path
Get-Process qs, qsw -ErrorAction SilentlyContinue | Where-Object Path -like "$Quickshell\*" | Stop-Process -Force

if (Test-Path $shell) { Remove-Item -Recurse -Force $shell }
New-Item -ItemType Directory -Force $shell | Out-Null
Copy-Item -Recurse -Force "$repo\quickshell\*" $shell
Copy-Item -Recurse -Force "$repo\windows\quickshell\*" $shell

# What Config.qml's first run does with sh: without the file the islands are never filled. The desktop menu is off:
# its window covers the whole desktop, above the icons and the desktop widgets, and takes their clicks.
$config = Join-Path $env:USERPROFILE ".config\irori"
New-Item -ItemType Directory -Force $config, "$env:USERPROFILE\.cache\irori" | Out-Null
if (-not (Test-Path "$config\settings.json")) { Set-Content "$config\settings.json" '{ "deskMenu": false }' }

$env:HOME = $env:USERPROFILE -replace "\\", "/"
$env:QML_IMPORT_PATH = "$repo\windows\qml"
# shortcut: the plugin scan needs sh and jq, drop this once it is done in QML.
$env:IRORI_NO_PLUGINS = "1"

if ($Log) { & "$Quickshell\qs.exe" -c irori --no-color }
else { Start-Process "$Quickshell\qsw.exe" "-c irori" }
