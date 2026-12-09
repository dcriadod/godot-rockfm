# Plantilla XR para Pico 4 (Godot 4.8)

Proyecto base de realidad virtual para la Game Jam. Al abrirlo ya tenéis:

- Un mundo mínimo: suelo, una mesa con **cajas que se pueden coger** y un mini *escape*: un **puzzle de cajas** que activa el botón que abre la puerta.
- Las dos manos (modelos de XR Tools) siguiendo a los mandos.
- Movimiento: **joystick izquierdo** para andar, **joystick derecho** para girar a saltos,
  **gatillo derecho** para teletransportarse, **botón de agarre (grip)** para coger cosas y el **dedo índice** para pulsar botones.
- **Cómo se pulsa un botón:** con la punta del índice (tiene una bolita azul). Apretad el *grip* sin tocar el gatillo
  para que la mano señale, y bajad el dedo sobre el botón como si fuera un timbre. El gatillo dobla el índice y no sirve.
- Todo listo para exportar a las **Pico 4** como APK.

## Qué lleva dentro

| Carpeta / fichero | Para qué sirve |
|---|---|
| `escenas/main.tscn` | La escena principal. Aquí construís vuestro juego. |
| `escenas/reutilizables/` | Piezas para reutilizar: cartel, caja cogible, puerta, botón y zona de meta. |
| `scripts/main.gd` | Script de la escena principal (lógica general del juego). |
| `modelos/`, `texturas/`, `sonidos/` | Para vuestros recursos (`.glb`, `.png`, `.ogg`...). |
| `addons/godot-xr-tools/` | Godot XR Tools 4.5.2: manos, movimiento, coger objetos, botones... |
| `addons/godotopenxrvendors/` | Plugin OpenXR Vendors 5.2.1: soporte específico de Pico al exportar. |
| `openxr_action_map.tres` | Mapa de botones de OpenXR (incluye el perfil del mando de Pico 4). |
| `export_presets.cfg` | Preset de exportación **"Pico 4"** ya configurado. |

**No toquéis** las carpetas de `addons/`. Si algo se rompe ahí, volved a copiar la plantilla.

## Requisitos en cada PC (una sola vez)

1. **Godot 4.8 estándar** (no la versión .NET/C#). Todos los PCs del aula con **la misma** versión exacta.
2. **Plantillas de exportación** de esa misma versión: en Godot, *Editor > Administrar plantillas de exportación > Descargar e instalar*.
3. **OpenJDK 17** y el **Android SDK** (lo más fácil: instalar Android Studio y abrir el *SDK Manager*).
4. En Godot, *Editor > Configuración del editor > Exportar > Android*: rellenar la ruta del **Java SDK** y del **Android SDK**.

Guía oficial: <https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html>

## Preparar las gafas Pico 4 (una sola vez por gafas)

1. *Ajustes > General > Acerca de*: pulsad varias veces seguidas en **Versión del software** hasta que aparezca el modo desarrollador.
2. En *Ajustes > Desarrollador*, activad la **depuración USB**.
3. Conectad las gafas al PC por USB-C y, **dentro de las gafas**, aceptad el aviso de "¿Permitir depuración USB?".

## Primera exportación del proyecto

Las Pico necesitan la compilación con Gradle (el cargador de OpenXR va en el APK), así que:

1. Abrid el proyecto en Godot.
2. *Proyecto > Instalar plantilla de compilación de Android...* (crea la carpeta `android/`).
3. Con las gafas conectadas, pulsad el **icono de Android** (arriba a la derecha) para compilar e instalar directamente.
   También podéis hacer *Proyecto > Exportar... > Pico 4 > Exportar proyecto* y se genera `build/PlantillaXR.apk`.

La **primera** compilación tarda varios minutos porque Gradle descarga dependencias. Las siguientes son mucho más rápidas.

> **Consejo para el aula:** haced esa primera compilación en cada PC **antes** del día de la jam, así la caché de Gradle ya está descargada y no se satura la red con 10 equipos a la vez.

Para instalar un APK sin Godot: `adb install -r build/PlantillaXR.apk`.

## Probar sin gafas

Si abrís la escena en el PC sin gafas conectadas, Godot avisa de que OpenXR no ha podido arrancar y se ve en modo normal (sin manos). Es lo esperado: para probar en VR hay que instalarlo en las Pico.

## Ajustes importantes ya hechos (por si os preguntáis por qué)

- **Renderizador Mobile** (el recomendado para VR autónoma en Godot 4) y compresión de texturas ETC2/ASTC.
- **Renderizado foveado** en nivel alto y dinámico: los bordes de la imagen se dibujan con menos resolución. Da bastantes FPS.
- **`xr/openxr/foveation_eye_tracked = false`**: las Pico 4 no tienen seguimiento ocular y con esa opción activada la app se cierra nada más abrirla. **No la activéis.**
- **El dedo que pulsa (`DedoIndice` > `Poke`) cuelga del mando**, no del modelo de la mano: es un `BoneAttachment3D`
  con *esqueleto externo* apuntando al de la mano. Si añadís nodos *dentro* del modelo importado de la mano,
  en el PC funcionan pero **desaparecen al exportar** a las gafas.
- Capas de física con nombre (las que usa XR Tools): *Static World* para suelo y paredes, *Pickable Objects* para lo que se puede coger, etc.

## Escenas reutilizables

Una escena (`.tscn`) se puede meter dentro de otra todas las veces que queráis: se hace una vez y se usa en muchos sitios.
Arrastrad el fichero desde el panel *Sistema de archivos* a la escena, y cambiad sus opciones en el **Inspector**. Se ve el cambio al momento.

| Escena | Opciones en el Inspector | Señales / métodos |
|---|---|---|
| `cartel.tscn` | texto, tamaño de letra, colores, tamaño del panel, con poste | — (cambiad `texto` desde código y se actualiza) |
| `caja_cogible.tscn` | color, tamaño | las de XR Tools: `picked_up`, `dropped`... |
| `puerta.tscn` | ancho, alto, color, ángulo, duración, empieza abierta | `abrir()`, `cerrar()`, `alternar()`; señales `abierta`, `cerrada` |
| `boton.tscn` | color, etiqueta, altura | señales `pulsado`, `soltado` |
| `zona_meta.tscn` | tamaño, visible en juego, solo una vez | señales `jugador_entro`, `jugador_salio` |
| `receptor.tscn` | clave, color de la placa, altura, etiqueta | señal `cambiado(correcto)`; propiedad `es_correcto` |

Además:

- `caja_cogible.tscn` tiene una **clave** (por ejemplo `"rojo"`): es el nombre con el que la reconocen los receptores.
- `boton.tscn` tiene **activo**: si está desactivado se ve gris y no emite `pulsado`.
- `puzzle_receptores.gd`: ponedlo en un `Node3D` y meted los `Receptor` como hijos. Emite `resuelto` cuando todos
  tienen su caja correcta y `deshecho` si luego se quita alguna.

En `main.tscn` está el ejemplo:

- Hay **cuatro carteles** que son la misma escena con distinto texto y color (ESCAPE, pista, instrucciones y SALIDA).
- **Puzzle:** en `Mundo/Escape/PuzzleCubos` hay tres receptores. La pista dice el orden (cielo = azul, sol = amarillo,
  fuego = rojo). La luz de cada pedestal se pone verde si la caja es la buena y roja si no.
  Al resolverlo, `scripts/main.gd` activa el botón; si se quita una caja, se vuelve a desactivar.
- La señal `pulsado` del botón está conectada a `alternar()` de la puerta. Lo podéis ver en la pestaña *Nodo > Señales*.
- Cuando el jugador entra en la zona de salida, `scripts/main.gd` cambia el texto del cartel a "¡HAS ESCAPADO!".

Si mejoráis la escena original (por ejemplo, le ponéis un marco al cartel), **todas** las copias cambian a la vez. Esa es la gracia de reutilizar.

## Añadir cosas rápidamente

- **Un objeto que se pueda coger:** arrastrad `escenas/reutilizables/caja_cogible.tscn`. Si queréis otra forma, haced *Escena > Nueva escena heredada* de `addons/godot-xr-tools/objects/pickable.tscn` y ponedle vuestra malla y colisión.
- **Paredes / suelo:** `StaticBody3D` + `MeshInstance3D` + `CollisionShape3D` (como el suelo de la escena).
- **Un modelo 3D** (Tinkercad/Blender/Sketchfab): exportadlo en **.glb**, copiadlo a `modelos/` y arrastradlo a la escena.

## Cambiar de versión de Godot

La plantilla se creó en 4.7 y se pasó a **4.8** en diciembre de 2026 (con la 4.8 RC1).
Para pasar a la 4.8 estable o a una versión posterior:

1. Haced una copia del proyecto (o un commit si usáis git).
2. Instalad la nueva versión de Godot y **sus** plantillas de exportación.
3. Abrid el proyecto con ella y aceptad la actualización que propone.
4. **Borrad la carpeta `android/`** y volved a hacer *Proyecto > Instalar plantilla de compilación de Android*. Esa carpeta depende de la versión exacta de Godot.
5. Mirad si hay versiones nuevas de XR Tools y de OpenXR Vendors en la AssetLib (*AssetLib > buscar*) y, si las hay, reemplazad las carpetas de `addons/`.
6. Exportad a unas gafas y comprobad que arranca antes de repartirlo.

## Créditos y licencias

- Godot Engine — MIT.
- Godot XR Tools — MIT (ver `addons/godot-xr-tools/LICENSE`).
- Godot OpenXR Vendors — MIT (ver `addons/godotopenxrvendors/LICENSE`).
