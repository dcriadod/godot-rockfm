# Estado del proyecto

## Qué es
Juego VR de gladiadores (estilo arena cuerpo a cuerpo) en Godot 4.8 para Pico 4, montado sobre
la plantilla del profesor (`github/plantilla_xr_pico4`).

## Qué se tomó de la plantilla
- `project.godot`: renderer Mobile, OpenXR, foveación, 90 Hz, MSAA, mismas opciones que la plantilla.
- `export_presets.cfg`: preset **"Pico 4"** (con Gradle). Cambiados nombre del paquete, ruta del APK y filtros de exclusión.
- `openxr_action_map.tres` de la plantilla.
- `main.tscn` arranca la RV con el nodo `StartXR` de XR Tools (90 Hz) y `main.gd` sigue el esquema de la plantilla.
- Manos `ManoIzquierda`/`ManoDerecha` con `DedoIndice` + `Poke` para pulsar botones.
- `addons/` iguales a la plantilla (XR Tools 4.5.2, OpenXR Vendors 5.2.1).

## Probado
- PC (Windows), sin gafas: prueba de humo 30/30 y capturas correctas con el renderer Mobile.
- Gafas: **pendiente**.

## Problemas abiertos / riesgos
- Antes se usaba el renderer Compatibility por un posible error de shader en las gafas que no se llegó a confirmar.
  Si en las Pico 4 sale pantalla negra o errores de shader, volver a `gl_compatibility` en `project.godot`.
- Si va lento: bajar las texturas de 2k a 1024 px.

## Siguientes pasos
1. Instalar `build/gafas_juego.apk` en las Pico 4 (`adb install -r build/gafas_juego.apk`) y probar.
2. Si falla, revisar `adb logcat`.
3. Menú de pausa y opciones de confort.

## Comprobaciones
`powershell -File tools/run_checks.ps1` (prueba de humo, capturas y APK). `-SkipExport` para no exportar.
