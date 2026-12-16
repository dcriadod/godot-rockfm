# Plan de tareas

## Hito 0: entorno
- [x] Plantillas de exportación, JDK 17, SDK de Android y ADB.
- [x] Proyecto Godot creado.
- [x] Godot XR Tools y Godot OpenXR Vendors instalados.
- [ ] Activar el modo desarrollador de las Pico.
- [ ] Inicializar Git.

## Hito 1: escena XR base
- [x] OpenXR activado.
- [x] Jugador con cámara, mandos, manos, agarre, movimiento y giro.
- [ ] Probar en PC con Pico Connect / SteamVR.

## Hito 2: exportar a Pico
- [x] Preset de exportación "Pico".
- [ ] Instalar en el visor y comprobar FPS.

## Hito 3: interacción
- [x] Movimiento suave (joystick izq.) y giro por saltos de 30° (joystick der.).
- [x] Agarrar y lanzar objetos.

## Hito 4: mecánica principal
- [x] Fusil: gatillo dispara, A/X o B/Y recarga, munición en el arma, fogonazo, trazadoras, vibración.
- [x] Cuchillos: daño según velocidad del golpe.
- [x] Enemigos (facción ficticia): cuerpo a cuerpo y tiradores con láser de aviso.
- [x] Gore: sangre, manchas, desmembramiento, decapitación, enemigos que revientan.
- [x] Oleadas, puntuación, vida, curación entre oleadas, muerte y reinicio.
- [x] Prueba automática: `tests/smoke.tscn`.

## Hito 5: pulido
- [x] Gráficos: texturas CC0 (ambientCG), enemigos con equipo, fusil con mira de punto rojo, recinto militar.
- [x] Sonido real CC0 (OpenGameArt). Créditos en `assets/CREDITS.md`.
- [x] Récord guardado en `user://save.cfg` (HUD de muñeca, mesa de armas, pantalla de muerte).
- [x] Confort: viñeteado al moverse y girar, giro por saltos, 90 Hz con física sincronizada, foveated rendering, destello de daño suave.
- [ ] Menú de pausa y opciones de confort (teletransporte, giro suave).
- [ ] Medir FPS y ajustar el ángulo de agarre del fusil en las Pico 4.

Comprobaciones: `powershell -File tools/run_checks.ps1` (prueba de humo, capturas y APK).
