# Esporta la versione per Windows in build\ (exe + carto.dll). Richiede i template di esportazione di Godot
# (Editor > Gestisci template, oppure estrarre windows_*_x86_64*.exe e version.txt in %APPDATA%\Godot\export_templates\<versione>).
# -Target Linux|Mac: serve anche tools/build_cross.sh e i template linux_release.x86_64 / macos.zip. Vedi docs/PIATTAFORME.md.
# -Demo: esporta la demo (primo atto) in build\demo.
param([switch]$Demo, [ValidateSet('Windows', 'Linux', 'Mac')][string]$Target = 'Windows')
. "$PSScriptRoot\common.ps1"
$ErrorActionPreference = 'Continue'
$lib = @{ Windows = 'carto.dll'; Linux = 'libcarto.so'; Mac = 'libcarto.dylib' }[$Target]
if (-not (Test-Path (Join-Path $script:Bin $lib))) {
    if ($Target -eq 'Windows') { & "$PSScriptRoot\build.ps1" } else { Write-Host "Manca bin\$lib : bash tools/build_cross.sh" -ForegroundColor Red; exit 1 }
}
$sub = @{ Windows = ''; Linux = 'linux'; Mac = 'mac' }[$Target]
$dir = if (-not $Demo) { "build\$sub" } elseif ($sub) { "build\demo-$sub" } else { 'build\demo' }
$out = Join-Path $script:Root $dir
$ext = @{ Windows = '.exe'; Linux = '.x86_64'; Mac = '-mac.zip' }[$Target]
$name = $(if ($Demo) { 'IlCartografo-Demo' } else { 'IlCartografo' }) + $ext
$preset = @{ Windows = 'Windows'; Linux = 'Linux'; Mac = 'macOS' }[$Target]
if ($Demo) { $preset = if ($Target -eq 'Windows') { 'Demo' } else { "$preset Demo" } }
New-Item -ItemType Directory -Force $out | Out-Null
$godot = Get-GodotExe -Console
# (con la finestra, non --headless: solo cosi' gli shader finiscono gia' compilati nel pacchetto)
& $godot --path $script:Root --export-release $preset (Join-Path $out $name) 2>&1 | Select-Object -Last 6
if (-not (Test-Path (Join-Path $out $name))) { Write-Host 'ESPORTAZIONE FALLITA' -ForegroundColor Red; exit 1 }
Write-Host "Esportato in $out" -ForegroundColor Green
