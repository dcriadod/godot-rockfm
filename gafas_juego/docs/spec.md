# Especificación: Juego VR en Godot

> Los valores marcados con (SUPUESTO) son por defecto. Cámbialos si no aplican.

## 1. Visión
- Concepto: shooter arcade en VR. El jugador es un soldado israelí con un arma y elimina oleadas de enemigos.
- Género: shooter arcade de oleadas, primera persona, VR.
- Enemigos: facción ficticia genérica (robots o mercenarios inventados). No se representan grupos reales étnicos, nacionales ni religiosos.
- Tono: arcade, sin gore, sin lugares ni eventos reales del conflicto.
- Jugadores: 1 (SUPUESTO)
- Alcance inicial: prototipo jugable de 5 a 10 minutos (SUPUESTO)

## 2. Plataforma y tecnología
| Elemento | Decisión |
|---|---|
| Motor | Godot 4.3 o superior, versión estándar (SUPUESTO) |
| Lenguaje | GDScript |
| Visor objetivo | Pico (modelo por confirmar), standalone Android |
| API XR | OpenXR |
| Renderer | Compatibility (o Mobile si el rendimiento lo permite) |
| Plugins | Godot XR Tools, Godot OpenXR Vendors (Asset Library) |
| Pruebas en PC | Pico Connect / SteamVR, o simulador XR |

## 3. Requisitos funcionales
- RF1. El jugador ve y se mueve en un entorno 3D con cabeza y mandos rastreados.
- RF2. Locomoción: movimiento suave con joystick izquierdo y giro por saltos con el derecho.
- RF3. Puede agarrar, soltar y lanzar objetos con el botón de agarre (grip).
- RF4. Interactúa con elementos (botones, palancas, UI en el mundo) mediante puntero o toque.
- RF5. Mecánica principal: arma agarrable con disparo y recarga manual; oleadas de enemigos que avanzan o disparan; puntuación, vida del jugador y fin de partida.
- RF6. Menú de pausa accesible desde el mando.

## 4. Requisitos no funcionales
- RNF1. 72 FPS estables en Pico (objetivo 90 si es posible).
- RNF2. Confort: viñeteado durante el movimiento, giro por saltos, sin aceleraciones bruscas de cámara.
- RNF3. Límite de presupuesto gráfico: bajo número de draw calls, texturas comprimidas (ASTC), sombras mínimas, iluminación horneada.
- RNF4. Tiempo de arranque menor de 15 s.

## 5. Controles (Pico)
| Acción | Entrada |
|---|---|
| Mover | Joystick izquierdo |
| Girar | Joystick derecho (saltos de 30 grados) |
| Agarrar | Grip (ambos mandos) |
| Acción principal | Gatillo |
| Menú | Botón de menú (mando izquierdo) |

## 6. Arquitectura del proyecto
```
res://
  addons/            # godot-xr-tools, godot_openxr_vendors
  scenes/
    main.tscn        # escena de entrada con XROrigin3D
    levels/
    player/
    objects/
    ui/
  scripts/
  assets/
    models/ textures/ audio/
  docs/
```
- `main.tscn` inicializa OpenXR y carga niveles.
- El jugador es una escena propia (`XROrigin3D`, `XRCamera3D`, dos `XRController3D`).
- La lógica se separa de la presentación con señales.

## 7. Riesgos
- Rendimiento en Pico: medir pronto, en el visor, no en el editor.
- Mareo por locomoción: ofrecer teletransporte como alternativa.
- Compatibilidad entre versiones de Godot y de los plugins: fijar versiones.

## 8. Fuera de alcance (por ahora)
Multijugador, seguimiento de manos, realidad mixta, publicación en tienda.
