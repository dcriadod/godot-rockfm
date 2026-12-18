# Ejecuta la prueba de humo, las capturas y la exportación a Pico, con límite de tiempo por paso.
# Uso: powershell -File tools/run_checks.ps1 [-SkipExport] [-SkipShots]
# Resultado en %TEMP%\tenis_checks.txt (termina con FIN).
param([switch]$SkipExport, [switch]$SkipShots)
$g = 'C:\Users\LSanchezG\Documents\Godot_v4.8-stable_win64_console.exe'
$p = Split-Path $PSScriptRoot -Parent
$log = "$env:TEMP\tenis_checks.txt"
"" | Set-Content $log
function Run-Step($name, $argList, $seconds) {
  $out = "$env:TEMP\tenis_step_$name.txt"
  $proc = Start-Process $g -ArgumentList $argList -PassThru -WindowStyle Hidden `
    -RedirectStandardOutput $out -RedirectStandardError "$out.err"
  if (-not $proc.WaitForExit($seconds * 1000)) {
    Stop-Process -Id $proc.Id -Force
    "[$name] COLGADO tras $seconds s" | Add-Content $log
    return $false
  }
  "[$name] terminado" | Add-Content $log
  Get-Content "$out.err", $out -ErrorAction SilentlyContinue |
    Select-String 'SCRIPT ERROR|Parse Error' | Select-Object -First 8 |
    ForEach-Object { "  $($_.Line)" } | Add-Content $log
  return $true
}
Run-Step 'import' @('--headless', '--path', "`"$p`"", '--import') 400 | Out-Null
Remove-Item "$env:TEMP\tenis_smoke.log" -ErrorAction SilentlyContinue
for ($try = 1; $try -le 2; $try++) {
  if (Run-Step 'smoke' @('--headless', '--xr-mode', 'off', '--path', "`"$p`"", 'res://tests/smoke.tscn') 120) { break }
}
Get-Content "$env:TEMP\tenis_smoke.log" -ErrorAction SilentlyContinue | Select-String '^(OK|FAIL|TIMEOUT)' |
  ForEach-Object { "  $($_.Line)" } | Add-Content $log
if (-not $SkipShots) {
  Remove-Item "$env:TEMP\tenis_shot_*.png" -ErrorAction SilentlyContinue
  for ($try = 1; $try -le 2; $try++) {
    if (Run-Step 'shots' @('--path', "`"$p`"", '--resolution', '1280x720', '--xr-mode', 'off', 'res://tests/screenshot.tscn') 90) { break }
  }
}
if (-not $SkipExport) {
  Remove-Item "$p\build\tenis_vr.apk" -ErrorAction SilentlyContinue
  Run-Step 'export' @('--headless', '--path', "`"$p`"", '--export-debug', '"Pico 4"', 'build/tenis_vr.apk') 900 | Out-Null
  $apk = Get-Item "$p\build\tenis_vr.apk" -ErrorAction SilentlyContinue
  if ($apk) { "  APK: $([math]::Round($apk.Length / 1MB, 1)) MB" | Add-Content $log } else { "  APK: NO GENERADO" | Add-Content $log }
}
"FIN" | Add-Content $log
