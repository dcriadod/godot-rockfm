# CLAUDE.md — godot-xr-gamejam

Plantilla de realidad virtual en Godot para Pico 4, pensada para una game jam con alumnos.
David trabaja en este repo desde varios equipos (12-SACTOS, Windows, en el centro; rationalis, Linux).
**El repo es la única memoria compartida entre equipos.** Lo que no esté aquí no lo sabe el otro equipo.

## Rutina obligatoria

**Al empezar** (en cualquier equipo):

1. `git pull` (si hay cambios locales sin subir, avisar antes de nada).
2. Leer `docs/ESTADO.md`: estado actual, problemas abiertos y siguientes pasos.
3. Si existe, leer `CLAUDE.local.md`. Tiene las rutas y peculiaridades de *este* equipo y no está en git.

**Al terminar** (o antes de que David cambie de equipo):

1. Actualizar `docs/ESTADO.md`: qué se hizo, qué queda y en qué equipo se probó.
2. Proponer commit + push con un mensaje claro. **No hacer commit ni push sin que David lo confirme.**
3. Avisar si quedan archivos sin seguimiento o cambios que no deberían subirse.

## Convenciones

- Documentación y comentarios en **español**.
- La guía del proyecto para alumnos es `plantilla_xr_pico4/LEEME.md`, y la serie de mini-proyectos está en `SERIE_PROYECTOS.md`.
- Guía de instalación de un PC de alumno: `docs/INSTALACION_ALUMNOS.md`.
- No modificar `plantilla_xr_pico4/addons/` (XR Tools y OpenXR Vendors) salvo para actualizar las versiones.
- No subir `.godot/`, `android/`, `build/*.apk` ni `export_credentials.cfg`.
- Rutas absolutas y datos propios de una máquina, **nunca** en archivos versionados: van en `CLAUDE.local.md`, que está en `.gitignore`.
- Versión de Godot: el proyecto está en **4.8** (`config/features`; migrado desde 4.7 el 2026-12-09 con la 4.8 RC1).
  **Todos los equipos (rationalis incluido) deben usar la misma 4.8 y sus plantillas de exportación.**
  Abrirlo con otra versión reescribe `project.godot` y los `.import`: no subir ese cambio sin decidirlo antes.
- Antes de instalar algo grande (Godot, plantillas de exportación, componentes del SDK), preguntar a David.

## Probar

- En PC sin gafas: abrir `plantilla_xr_pico4/project.godot` y ejecutar. OpenXR avisa de que no arranca y se ve en modo normal.
- En las gafas: preset de exportación **"Pico 4"** (con Gradle). Ver `plantilla_xr_pico4/LEEME.md`.
- Comprobación rápida sin abrir el editor: `godot --headless --path plantilla_xr_pico4 --import` (hacerlo en una copia si la versión de Godot no es la del proyecto).
  El ejecutable de Godot 4.8 de cada equipo está en su `CLAUDE.local.md`.
- Para ejecutar un script o una escena sin pantalla hay que añadir `--xr-mode off`; si no, se queda colgado esperando a OpenXR.
