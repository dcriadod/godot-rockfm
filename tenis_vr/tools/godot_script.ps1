# Ejecuta un script de herramientas de Godot sin ventana (p. ej. tools/bake_players.gd).
# Uso: powershell -File tools/godot_script.ps1 tools/bake_players.gd
# Salida en %TEMP%\tenis_tool.txt; al terminar escribe "FIN" en %TEMP%\tenis_tool_done.txt
param([string]$Script, [int]$Seconds = 900)
$g = 'C:\Users\LSanchezG\Documents\Godot_v4.8-stable_win64_console.exe'
$p = Split-Path $PSScriptRoot -Parent
Remove-Item "$env:TEMP\tenis_tool_done.txt" -ErrorAction SilentlyContinue
$proc = Start-Process $g -ArgumentList @('--headless', '--xr-mode', 'off', '--path', "`"$p`"", '--script', $Script) -PassThru -WindowStyle Hidden `
  -RedirectStandardOutput "$env:TEMP\tenis_tool.txt" -RedirectStandardError "$env:TEMP\tenis_tool.err"
if (-not $proc.WaitForExit($Seconds * 1000)) { Stop-Process -Id $proc.Id -Force; "COLGADO" | Set-Content "$env:TEMP\tenis_tool_done.txt" }
else { "FIN" | Set-Content "$env:TEMP\tenis_tool_done.txt" }
