# Uccide il gioco mentre salva a ciclo continuo, molte volte, e controlla che resti sempre una partita leggibile.
# Uso: powershell -File tests\kill_save.ps1 [-Times 30]     (scrive solo in user://test)
param([int]$Times = 30)
. "$PSScriptRoot\..\tools\common.ps1"
$ErrorActionPreference = 'Continue'
$godot = Get-GodotExe -Console
$common = @('--headless', '--path', $script:Root, '--script', 'res://tests/robust_test.gd', '--', '--carto-test', '--carto-savetest')
$log = Join-Path ([IO.Path]::GetTempPath()) 'carto_kill.txt'
$bad = 0; $copies = 0
for ($i = 0; $i -lt $Times; $i++) {
    $args_ = ($common + '--save-forever') | ForEach-Object { if ($_ -match ' ') { "`"$_`"" } else { $_ } }
    $p = Start-Process -FilePath $godot -ArgumentList $args_ -PassThru -WindowStyle Hidden -RedirectStandardOutput $log
    Start-Sleep -Milliseconds (2500 + (Get-Random -Maximum 700))
    # /T: la versione "console" di Godot e' un guscio che lancia il programma vero
    & taskkill /F /T /PID $p.Id 2>&1 | Out-Null
    $out = & $godot @common --save-check 2>&1 | ForEach-Object { "$_" } | Where-Object { $_ -match '^RESTA' }
    if ($LASTEXITCODE -ne 0) { $bad++; Write-Host "FAIL  giro $i $out" -ForegroundColor Red }
    if ($out -match 'copia') { $copies++ }
    if ($i % 10 -eq 0) { Write-Host $out }
}
Write-Host "Chiusure improvvise: $Times, partite perse: $bad, riprese dalla copia: $copies"
exit $bad
