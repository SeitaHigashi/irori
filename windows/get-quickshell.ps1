# Downloads what irori needs on Windows into one folder: nunreasonable/quickshell-windows and the two fonts.
# The checksums are pinned, so a changed download stops here.
#   windows\get-quickshell.ps1 -Out C:\irori-quickshell
param([Parameter(Mandatory)][string]$Out)
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"   # Windows PowerShell downloads many times slower with the bar
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Get-Zip($url, $sha256, $to) {
  $zip = Join-Path ([IO.Path]::GetTempPath()) ([IO.Path]::GetFileName($url))
  Invoke-WebRequest -UseBasicParsing $url -OutFile $zip
  if ((Get-FileHash $zip).Hash -ne $sha256) { Remove-Item $zip; throw "Checksum mismatch: $url" }
  Expand-Archive $zip $to -Force
  Remove-Item $zip
}

Get-Zip "https://github.com/nunreasonable/quickshell-windows/releases/download/v0.3.2-win2/quickshell-0.3.2-win2-windows-x64.zip" `
  "2DB266904EBC8D0D4BCD4F73BC83A18E4A74599253337C803A38208A2CEC5ECE" $Out
# qs.exe loads the fonts folder beside it for itself only, nothing is installed.
$tmp = Join-Path ([IO.Path]::GetTempPath()) "irori-fonts"
Get-Zip "https://github.com/rsms/inter/releases/download/v4.1/Inter-4.1.zip" `
  "9883FDD4A49D4FB66BD8177BA6625EF9A64AA45899767DDE3D36AA425756B11E" $tmp
Get-Zip "https://github.com/ryanoasis/nerd-fonts/releases/download/v3.4.0/JetBrainsMono.zip" `
  "76F05FF3ACE48A464A6CA57977998784FF7BDBB65A6D915D7E401CD3927C493C" $tmp
New-Item -ItemType Directory -Force "$Out\fonts" | Out-Null
Copy-Item "$tmp\Inter.ttc", "$tmp\JetBrainsMonoNerdFont-Regular.ttf", "$tmp\JetBrainsMonoNerdFont-Bold.ttf" "$Out\fonts"
Remove-Item -Recurse $tmp
