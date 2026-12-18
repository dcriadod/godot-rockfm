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

## Movimiento y confort
- 72 Hz (en `main.tscn`, nodo StartXR). Si va sobrado en las gafas, se puede subir a 90.
- Giro suave a 1,6 rad/s (unos 90°/s) con viñeteado al girar y al andar. Para volver al giro por saltos: `turn_mode = 1` en `MovementTurn` de `player.tscn`.
- Andar a 1,8 m/s. Sombras a 2048 px y 20 m para ganar rendimiento.
- En PC: vsync y física al ritmo del monitor.

## Puñetazos y agarre
- `scripts/player/fist.gd` (nodo `Fist` en cada mano): con la mano vacía, golpear rápido (más de 2 m/s) es un puñetazo.
  El daño depende de la velocidad, hasta 45, y no corta miembros.
- Grip con la mano vacía sobre un enemigo vivo: se le agarra y se le arrastra o levanta. Al soltar sale lanzado y queda aturdido.
  Se suelta solo a los 3,5 s (el bruto a los 2 s).
- Los cadáveres y los miembros cortados se cogen con el grip (son `XRToolsPickable`).

## Movimiento tipo GORN
- `scripts/player/movement_gorn.gd` (nodo `MovementGorn` en `Player`): mantener A o X y tirar del aire hacia uno.
  Inercia al soltar. El joystick izquierdo sigue funcionando.

## Combate y variedad
- Arrancar miembros: agarrar brazo, pierna o cabeza (grip) y dar un tirón fuerte. El trozo se queda en la mano.
- Lanzar enemigos: al soltarlos rápido chocan contra muros, otros gladiadores o los muros de pinchos y reciben daño.
- Escudo (`scenes/weapons/shield.tscn`): bloquea golpes y flechas, y empuja. Martillo a dos manos (`hammer.tscn`). La lanza también va a dos manos.
- Los enemigos bloquean de frente y esquivan (`enemy.gd`, tabla `STATS`).
- Tipos nuevos: arquero (dispara flechas de lejos), reciario (red que frena + tridente largo), jefe cada 5 rondas.
  Mallas horneadas con `tools/bake_ubc.gd` (tipos 2 y 3).
- Trampas: 4 rejillas de pinchos en el suelo (`scripts/spike_trap.gd`) y 2 muros con pinchos.
- El público lanza armas de vez en cuando y tras un combo de 3.

## Ambiente
- El público ovaciona bajas, decapitaciones y combos, suelta un "oooh" en los golpes fuertes y abuchea tras 18 s sin acción.
  Sonidos sintetizados con `tools/bake_crowd_sfx.gd` (`cheer`, `boo`, `gasp`, `bow`).
- Emperador en su palco: al acabar cada ronda, pulgar arriba (puntos y vida) si se ha recibido poco daño o se ha ido rápido.

## Probado
- PC (Windows), sin gafas: prueba de humo 62/62 y capturas correctas con el renderer Mobile.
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
