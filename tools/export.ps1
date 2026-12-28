# Esporta la versione per Windows in build\ (exe + carto.dll). Richiede i template di esportazione di Godot
# (Editor > Gestisci template, oppure estrarre windows_*_x86_64*.exe e version.txt in %APPDATA%\Godot\export_templates\<versione>).
# -Demo: esporta la demo (primo atto) in build\demo.
param([switch]$Demo)
. "$PSScriptRoot\common.ps1"
$ErrorActionPreference = 'Continue'
if (-not (Test-Path (Join-Path $script:Bin 'carto.dll'))) { & "$PSScriptRoot\build.ps1" }
$out = Join-Path $script:Root $(if ($Demo) { 'build\demo' } else { 'build' })
$name = if ($Demo) { 'IlCartografo-Demo.exe' } else { 'IlCartografo.exe' }
$preset = if ($Demo) { 'Demo' } else { 'Windows' }
New-Item -ItemType Directory -Force $out | Out-Null
$godot = Get-GodotExe -Console
# (con la finestra, non --headless: solo cosi' gli shader finiscono gia' compilati nel pacchetto)
& $godot --path $script:Root --export-release $preset (Join-Path $out $name) 2>&1 | Select-Object -Last 3
if (-not (Test-Path (Join-Path $out $name))) { Write-Host 'ESPORTAZIONE FALLITA' -ForegroundColor Red; exit 1 }
Write-Host "Esportato in $out" -ForegroundColor Green
