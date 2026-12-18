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
- **Contenido:** escena `main.tscn` con **tres salas encadenadas**, cada una con el mismo puzzle de cajas
  (cajas → receptores → botón ABRIR → puerta de salida), y una zona final de salida.
  - Puzzles encadenables en `escenas/puzzles/`: `puzzle_base.tscn` (clase `PuzzleBase` + nodo `Sala` que genera suelo,
    paredes, techo invisible, puertas y marcadores *Entrada*/*Salida*), `puzzle_cajas.tscn` (escena heredada de ejemplo)
    y `cadena_puzzles.gd` (coloca cada sala con su entrada en la salida de la anterior).
  - Escenas reutilizables: cartel, caja cogible, puerta, botón, receptor, zona de meta, puzzle de receptores.
  - Idea para la jam: cada equipo hace un puzzle heredando de `puzzle_base.tscn` y luego se meten todos en la cadena.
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

4. **Puzzles encadenados sin probar en el editor ni en las gafas.** Probado el 2026-12-09 en rationalis solo con un script
   *headless* sobre una copia (4.8 RC3): colocación de las tres salas y de la zona final, salida lateral, puertas
   y señales. Pendiente:
   - Abrir `main.tscn` en el editor y comprobar que se ven las salas (el nodo `Sala` es `@tool`) y que no queda la escena «modificada» al abrirla.
   - Recorrerlo con las gafas: que la puerta de entrada no golpee al cerrarse y que el teletransporte no pase por encima de las paredes.
   - Si dos salas giran hacia el mismo lado (izquierda + izquierda), la tercera puede solaparse con la primera. La cadena no lo comprueba.
5. **rationalis no tiene el binario de Godot 4.8** (visto el 2026-12-16). `~/Applications/godot-4.8-rc3/` ya no existe
   y no hay ningún `Godot_v4.8*` en el disco; solo quedan las plantillas en `~/.local/share/godot/export_templates/4.8.rc3/`.
   Hasta reinstalarlo, en este equipo no se puede abrir ni exportar el proyecto (la 4.7.2 del sistema no vale).
6. **Ejecutar el proyecto sin pantalla se cuelga** (`--headless` con un script o una escena) porque OpenXR está activado.
   Con `--xr-mode off` funciona. `--import` no se ve afectado.

## Siguientes pasos

- [x] **rationalis:** instalada la 4.8 **RC3** como binario suelto con sus plantillas (en AUR ya no estaba la RC1).
      Importando una copia del proyecto no se reescribe nada.
- [ ] **12-SACTOS:** pasar de la RC1 a la RC3 (con sus plantillas) para que los dos equipos usen la misma.
- [ ] Probar los puzzles encadenados en el editor y en las gafas (problema abierto 4).
- [ ] rationalis: primera exportación con la RC3 (no hecha todavía).
- [ ] Probar la plantilla en las gafas desde 12-SACTOS con la 4.8 y confirmar el espejo con `tools/espejo_pico.bat`.
- [ ] Cuando salga la 4.8 estable, pasar todos los PCs a ella (LEEME › «Cambiar de versión de Godot»).
- [ ] Hacer la primera compilación en cada PC del aula antes de la jam (caché de Gradle).
- [ ] **rationalis:** volver a instalar la 4.8 (la misma que 12-SACTOS) y corregir la ruta en `CLAUDE.local.md` (problema abierto 5).
- [ ] Probar *Proyecto › Setup Android Build...* en un PC limpio y anotar qué componentes del SDK instala y dónde.
- [ ] Decidir si se reparte un mismo keystore de depuración en el aula.
- [ ] Empezar `SERIE_PROYECTOS.md` paso 1.

## Equipos

Las rutas concretas de cada equipo van en su `CLAUDE.local.md`, que no se versiona.

| | 12-SACTOS (aula, Windows 11) | rationalis (Linux) |
|---|---|---|
| Godot | 4.8 RC1 (**pasar a RC3**) | **Falta**: el binario suelto de la 4.8 RC3 ya no está (2026-12-16). El del sistema sigue en 4.7.2 (pacman) y no se usa para este proyecto |
| Plantillas de exportación | 4.8.rc1 | 4.8.rc3 |
| JDK 17 | Sí, pero Godot apunta a JDK 22 y exporta bien | Sí (17 por defecto) |
| Android SDK | El que gestiona Godot: build-tools 35/36.1, android-36 | build-tools 34/36.1, android-34/36 |
| Runtime OpenXR en PC | Ninguno | Ninguno |
| Exportación probada | Sí, APK de 87 MB con 4.8 RC1 (2026-12-09) | Con 4.7 (antes de migrar); con la RC3 todavía no |

## Historial

- **2026-12-16 (rationalis):**
  - Requisitos de instalación al día con Godot 4.8 en `LEEME.md` y `docs/INSTALACION_ALUMNOS.md`:
    - Camino recomendado: *Proyecto › Setup Android Build...*, que descarga e instala el JDK y el Android SDK (novedad de 4.8, según la documentación oficial).
    - Camino a mano: JDK 17, `build-tools` 36.1.0, `android-36`, `platform-tools`, `cmdline-tools` y licencias.
      Las versiones salen del `config.gradle` de la plantilla Android de la 4.8 RC3 (Gradle 8.14.5).
  - Visto que falta el binario de la 4.8 RC3 en este equipo (problema abierto 5). No se ha exportado ni abierto el proyecto.

- **2026-12-09 (rationalis):**
  - `git pull` de la migración a 4.8. Instalada la 4.8 RC3 (binario suelto) y sus plantillas. La RC3 no reescribe nada del proyecto migrado con la RC1.
  - Puzzles encadenables: `escenas/puzzles/` (`PuzzleBase`, `Sala`, `CadenaPuzzles` y el ejemplo `puzzle_cajas.tscn`).
    `main.tscn` pasa de un solo escape room a tres salas encadenadas. El suelo grande se queda como vestíbulo (8 × 5 m),
    para que no se solape con el de las salas.
  - LEEME: nueva sección «Puzzles encadenables (uno por equipo)».

- **2026-12-09 (12-SACTOS):**
  - Primer clon en este equipo.
  - Proyecto migrado a 4.8 RC1:
    - Al abrirlo, el editor reescribió `project.godot` (feature "4.8" y autoloads de `uid://` a ruta) y 47 ficheros `.import`, que ganan opciones nuevas.
    - Exportación comprobada sobre una copia: funciona.
  - Preset «Pico 4»: añadido `exclude_filter="addons/godot-xr-tools/examples/*"`.
  - Diagnosticado el espejo en negro de scrcpy (gafas dormidas). Añadido `tools/espejo_pico.bat`.
  - Añadidos `CLAUDE.md`, `.gitattributes` (LF en todos los equipos), `docs/ESTADO.md` y `docs/INSTALACION_ALUMNOS.md`. `CLAUDE.local.md` queda ignorado.
