@echo off
rem Muestra en el monitor lo que ve el ojo izquierdo de las Pico 4 (scrcpy por USB).
rem Requisitos: scrcpy instalado (winget install Genymobile.scrcpy) y depuracion USB aceptada en las gafas.
rem Si sale negro: las gafas estan dormidas porque nadie las lleva puestas (sensor de proximidad).
rem Ponoselas a alguien, o tapa el sensor de entre las lentes, y vuelve a lanzarlo.

where scrcpy >nul 2>nul
if errorlevel 1 (
    echo No encuentro scrcpy en el PATH. Instalalo con: winget install Genymobile.scrcpy
    pause
    exit /b 1
)
set "SCRCPY=scrcpy"

rem Despierta la pantalla de las gafas (si no, la captura sale negra)
adb shell input keyevent KEYCODE_WAKEUP >nul 2>nul

rem Pantalla de las Pico 4: 4320x2160 = dos ojos de 2160x2160. Recortamos el izquierdo.
"%SCRCPY%" --crop=2160:2160:0:0 --max-size=1080 --video-codec=h264 --no-audio --window-title="Pico 4 - ojo izquierdo" %*
