# Esporta la versione per Windows in build\ (exe + carto.dll). Richiede i template di esportazione di Godot
# (Editor > Gestisci template, oppure estrarre windows_*_x86_64*.exe e version.txt in %APPDATA%\Godot\export_templates\<versione>).
. "$PSScriptRoot\common.ps1"
$ErrorActionPreference = 'Continue'
if (-not (Test-Path (Join-Path $script:Bin 'carto.dll'))) { & "$PSScriptRoot\build.ps1" }
$out = Join-Path $script:Root 'build'
New-Item -ItemType Directory -Force $out | Out-Null
$godot = Get-GodotExe -Console
# (con la finestra, non --headless: solo cosi' gli shader finiscono gia' compilati nel pacchetto)
& $godot --path $script:Root --export-release "Windows" (Join-Path $out 'IlCartografo.exe') 2>&1 | Select-Object -Last 3
if (-not (Test-Path (Join-Path $out 'IlCartografo.exe'))) { Write-Host 'ESPORTAZIONE FALLITA' -ForegroundColor Red; exit 1 }
Write-Host "Esportato in $out" -ForegroundColor Green
