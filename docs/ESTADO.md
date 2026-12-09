# Estado del proyecto

> Leer al empezar y actualizar al terminar (ver `CLAUDE.md`). Lo más reciente, arriba.

## Resumen actual

- **Plantilla:** `plantilla_xr_pico4/`, en **Godot 4.8** (`config/features = "4.8", "Mobile"`), renderizador Mobile.
  - Migrada desde 4.7 el 2026-12-09 con la 4.8 RC1.
  - **Todos los equipos deben usar la misma 4.8**, rationalis también (ver la tabla de equipos).
- **Plugins:**
  - Godot XR Tools 4.5.2, activado como plugin del editor. Es la última estable; existe la 4.6.0-dev2, que no se usa.
  - Godot OpenXR Vendors 5.2.1, que requiere Godot 4.6 o superior; el plugin de Pico está activado en el preset.
  - No hace falta actualizar ninguno para 4.8.
- **Preset de exportación:** uno solo, **"Pico 4"**:
  - Android, Gradle activado, solo arm64-v8a, `xr_mode = OpenXR`, `enable_pico_plugin = true`, sin seguimiento de manos ni de cara.
  - Paquete `org.gamejam.plantillaxr`, salida `build/PlantillaXR.apk`.
  - Excluye `addons/godot-xr-tools/examples/*`.
- **Contenido:** escena `main.tscn` con un mini escape room (puzzle de cajas → botón → puerta → zona de salida)
  y escenas reutilizables (cartel, caja cogible, puerta, botón, receptor, zona de meta, puzzle de receptores).
- **Siguiente bloque docente:** la serie de mini-proyectos de `SERIE_PROYECTOS.md` (pasos 1 a 6, ninguno hecho todavía).

## Problemas abiertos

1. **La ventana espejo (scrcpy) sale en negro.** Diagnosticado el 2026-12-09 en 12-SACTOS: las gafas estaban dormidas
   (`mWakefulness=Asleep`) porque nadie las llevaba puestas. También `screencap` salía negro.
   - Con `adb shell input keyevent KEYCODE_WAKEUP` se ve la imagen: scrcpy graba unos 500 KB en 5 s, frente a unos 3 KB en negro.
   - Script: `tools/espejo_pico.bat` (recorta el ojo izquierdo). Detalles en `docs/INSTALACION_ALUMNOS.md`.
   - **Pendiente:** confirmarlo mirando la ventana con alguien jugando y la app de la plantilla abierta.
   - **Pendiente:** revisar qué opciones pasa a scrcpy la integración de Godot 4.8 (`export/android/scrcpy/*`). El recorte del ojo no está ahí.
2. **Avisos al exportar con 4.8 RC1.** Ninguno bloquea: el APK sale igual (87 MB).
   - `Script inherits from native type 'Node3D'…`: venía de `addons/godot-xr-tools/examples/fall_damage.tscn`.
     **Corregido** excluyendo `examples/*` en el preset, porque la plantilla no usa nada de esa carpeta.
   - `Viewport Texture must be set` ×6: salen de `viewport_2d_in_3d.tscn` y `virtual_keyboard.tscn` de XR Tools al exportar todos los recursos.
     Son inofensivos. Desaparecerán cuando se use `Viewport2Din3D` (paso 5 de la serie) o en una versión nueva de XR Tools.
   - `Property not found: xr/openxr/extensions/hand_tracking`: lo lee `addons/godot-xr-tools/xr/start_xr.gd:291`
     (rama de WebXR, que no se usa en las Pico). Es un ajuste que ya no existe en 4.8. No se toca, porque está en `addons/`.
3. **Firmas distintas entre PCs** (`INSTALL_FAILED_UPDATE_INCOMPATIBLE`): la app que había en las Pico venía de rationalis.
   Al ejecutar desde 12-SACTOS, la firma con otro `debug.keystore` y Android rechaza la actualización.
   - Resuelto el 2026-12-09 con `adb uninstall org.gamejam.plantillaxr` (gafas A9210, `PA94Y0MGK6230874G`).
   - Volverá a pasar cada vez que unas gafas cambien de PC. Las dos salidas están en `docs/INSTALACION_ALUMNOS.md` › *Problemas típicos*.
   - Pendiente de decidir: ¿un mismo keystore de depuración para todo el aula?

## Siguientes pasos

- [ ] **rationalis:** instalar la misma Godot 4.8 (RC1, o la estable si sale y se cambian todos) con sus plantillas de exportación,
      hacer `git pull` y comprobar que el proyecto abre sin reescribir nada.
- [ ] Probar la plantilla en las gafas desde 12-SACTOS con la 4.8 y confirmar el espejo con `tools/espejo_pico.bat`.
- [ ] Cuando salga la 4.8 estable, pasar todos los PCs a ella (LEEME › «Cambiar de versión de Godot»).
- [ ] Hacer la primera compilación en cada PC del aula antes de la jam (caché de Gradle).
- [ ] Decidir si se reparte un mismo keystore de depuración en el aula.
- [ ] Empezar `SERIE_PROYECTOS.md` paso 1.

## Equipos

Las rutas concretas de cada equipo van en su `CLAUDE.local.md`, que no se versiona.

| | 12-SACTOS (aula, Windows 11) | rationalis (Linux) |
|---|---|---|
| Godot | 4.8 RC1 | 4.7, donde se creó la plantilla. **Hay que poner la 4.8** |
| Plantillas de exportación | 4.8.rc1 | *por confirmar* (hacen falta las de 4.8) |
| JDK 17 | Sí, pero Godot apunta a JDK 22 y exporta bien | *por confirmar* |
| Android SDK | El que gestiona Godot: build-tools 35/36.1, android-36 | *por confirmar* |
| Runtime OpenXR en PC | Ninguno | *por confirmar* |
| Exportación probada | Sí, APK de 87 MB con 4.8 RC1 (2026-12-09) | Sí, con 4.7 (antes de migrar) |

## Historial

- **2026-12-09 (12-SACTOS):**
  - Primer clon en este equipo.
  - Proyecto migrado a 4.8 RC1:
    - Al abrirlo, el editor reescribió `project.godot` (feature "4.8" y autoloads de `uid://` a ruta) y 47 ficheros `.import`, que ganan opciones nuevas.
    - Exportación comprobada sobre una copia: funciona.
  - Preset «Pico 4»: añadido `exclude_filter="addons/godot-xr-tools/examples/*"`.
  - Diagnosticado el espejo en negro de scrcpy (gafas dormidas). Añadido `tools/espejo_pico.bat`.
  - Añadidos `CLAUDE.md`, `.gitattributes` (LF en todos los equipos), `docs/ESTADO.md` y `docs/INSTALACION_ALUMNOS.md`. `CLAUDE.local.md` queda ignorado.
