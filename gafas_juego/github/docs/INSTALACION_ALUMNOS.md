# Instalación de un PC de alumno (Windows)

Lo necesario para abrir la plantilla, exportarla e instalarla en unas Pico 4.
La columna **12-SACTOS** indica lo que ya está en el PC del aula (revisado el 2026-12-09).

| # | Componente | Qué hace falta | 12-SACTOS |
|---|---|---|---|
| 1 | Godot (versión estándar, no .NET) | **Godot 4.8**, la misma en todos los PCs | ✅ 4.8 RC1 en el Escritorio |
| 2 | Plantillas de exportación | Las de **la misma versión** que Godot | ✅ 4.8.rc1 |
| 3 | Java JDK | Lo instala Godot 4.8 (*Proyecto › Setup Android Build...*). A mano: OpenJDK 17 (sirven mayores) | ✅ `C:\Program Files\Java\jdk-17`. Godot apunta a JDK 22 y también exporta |
| 4 | Android SDK | Lo instala Godot 4.8. A mano: platform-tools, build-tools 36.1.0, platforms android-36, cmdline-tools y licencias aceptadas | ✅ El que gestiona Godot (`%APPDATA%\Godot\android-sdk`) |
| 5 | Rutas en Godot | Java SDK y Android SDK en la configuración del editor (las pone Godot si los instala él) | ✅ Configuradas |
| 6 | Primera compilación (caché de Gradle) | Exportar una vez antes de la jam | ✅ Hecha (APK de 87 MB) |
| 7 | adb | Viene con platform-tools | ✅ |
| 8 | Driver USB / permiso en las gafas | Aceptar la depuración USB dentro de las gafas | ❓ Sin probar (no había gafas conectadas) |
| 9 | Runtime OpenXR en el PC (opcional) | Solo para probar en el PC sin exportar (por ejemplo, Pico Connect o SteamVR) | ❌ Ninguno. No hace falta para exportar |
| 10 | scrcpy (opcional) | Ver en el monitor lo que ve la persona con las gafas | ✅ Instalado con winget y configurado en Godot |

## Versión de Godot

La jam se hace con **Godot 4.8**. El proyecto se migró desde 4.7 el 2026-12-09 con la 4.8 RC1.

- Todos los PCs del aula deben usar **exactamente la misma** versión, por ejemplo todos 4.8 RC1 o todos 4.8 estable.
  Si no, cada PC reescribe `project.godot` y los `.import` al abrir el proyecto.
- Si sale la 4.8 estable antes de la jam, conviene pasar todos los PCs a ella. Hay que seguir «Cambiar de versión de Godot» en `plantilla_xr_pico4/LEEME.md`.
- Abrir el proyecto con 4.7 **no** funciona bien una vez migrado.

## Pasos en un PC nuevo

1. **Godot:** descargar de <https://godotengine.org/download/archive/> la versión acordada (*Standard*, win64), descomprimirla en una carpeta fija (por ejemplo `C:\Godot`) y crear un acceso directo.
2. **Plantillas de exportación:** abrir Godot → *Editor › Administrar plantillas de exportación › Descargar e instalar*. Son unos 1 GB.
3. **Java y Android SDK (lo recomendado):** con el proyecto abierto, *Proyecto › Setup Android Build...*.
   También sale un aviso con enlace en *Proyecto › Exportar...* cuando faltan.
   - Godot 4.8 pregunta, descarga e instala el JDK y el Android SDK en una carpeta suya (en 12-SACTOS, `%APPDATA%\Godot\android-sdk`) y deja puestas las rutas.
   - No hace falta Android Studio. Sí hace falta internet.
   - Novedad de Godot 4.8: con 4.7 o anteriores hay que instalarlo todo a mano.
4. **A mano (alternativa al paso 3):**
   - **JDK:** OpenJDK 17, por ejemplo con `winget install EclipseAdoptium.Temurin.17.JDK`. Las versiones mayores funcionan (12-SACTOS exporta con la 22), pero la recomendada es la 17.
   - **Android SDK:** `platform-tools`, `build-tools` **36.1.0**, `platforms` **android-36** y `cmdline-tools`, con las licencias aceptadas.
     Son las versiones que pide la plantilla de compilación de Android de la 4.8 (`config.gradle`).
     La guía oficial añade el NDK 29.0.14206865 y CMake 3.22.1: la plantilla no compila código nativo y ha exportado sin ellos.
   - Con Android Studio, en el *SDK Manager*: *SDK Platforms* › Android 16 (API 36); *SDK Tools* › Build-Tools 36.1.0, Command-line Tools y Platform-Tools.
5. **Rutas en Godot** (solo si se instaló a mano): *Editor › Configuración del editor › Exportar › Android*:
   - **Java SDK Path:** la carpeta del JDK, no `bin`. Por ejemplo `C:\Program Files\Eclipse Adoptium\jdk-17…`.
   - **Android SDK Path:** la carpeta que contiene `platform-tools\adb.exe`. Con Android Studio suele ser `%LOCALAPPDATA%\Android\Sdk`.
6. **Primera exportación:**
   1. Abrir `plantilla_xr_pico4/project.godot`.
   2. *Proyecto › Instalar plantilla de compilación de Android*.
   3. *Proyecto › Exportar › Pico 4 › Exportar proyecto*.

   La primera vez tarda varios minutos porque Gradle descarga dependencias. Conviene hacerlo **antes** de la jam en todos los PCs.

## Preparar las gafas Pico 4 (una vez por gafas)

1. *Ajustes › General › Acerca de*: pulsar varias veces en **Versión del software** hasta que aparezca el modo desarrollador.
2. *Ajustes › Desarrollador*: activar **Depuración USB**.
3. Conectar al PC por USB-C y aceptar dentro de las gafas el aviso de depuración USB.
4. Comprobar en el PC con `adb devices`: debe salir un dispositivo como `device`, no `unauthorized`.

Después se instala desde Godot con el icono de Android (arriba a la derecha), o a mano con `adb install -r build/PlantillaXR.apk`.

## Problemas típicos

### La ventana de scrcpy (espejo de las gafas) sale en negro

**Causa:**
- Si nadie lleva puestas las gafas, el sensor de proximidad las pone a dormir y la pantalla se apaga. `adb shell dumpsys power` lo muestra como `mWakefulness=Asleep`.
- Mientras tanto, cualquier captura sale negra, también `adb exec-out screencap`.
- No es cosa del codec ni de scrcpy. Comprobado en 12-SACTOS (scrcpy 5.0.1, Pico 4 con PUI 5.14.4 / Android 14).

**Solución:**
1. Que alguien lleve puestas las gafas, o tapar el sensor de proximidad (está entre las lentes).
2. Despertarlas con `adb shell input keyevent KEYCODE_WAKEUP`.
3. Lanzar **`tools\espejo_pico.bat`**. Despierta las gafas y muestra solo el **ojo izquierdo**:
   ```
   scrcpy --crop=2160:2160:0:0 --max-size=1080 --video-codec=h264 --no-audio
   ```
   La pantalla de las Pico 4 es de 4320x2160: los dos ojos, uno al lado del otro. Sin recorte se ven los dos ojos juntos.

### `INSTALL_FAILED_UPDATE_INCOMPATIBLE … signatures do not match`

```
adb.exe: failed to install …apk: Failure [INSTALL_FAILED_UPDATE_INCOMPATIBLE:
Existing package org.gamejam.plantillaxr signatures do not match newer version; ignoring!]
```

**Causa:**
- Godot firma cada exportación de depuración con el `debug.keystore` del PC (`%APPDATA%\Godot\keystores\debug.keystore` en Windows, `~/.local/share/godot/keystores/debug.keystore` en Linux).
- Cada PC genera el suyo propio.
- Si las gafas ya tienen la app instalada desde **otro PC**, Android no deja actualizarla con una firma distinta.

En el aula pasará cada vez que unas gafas cambien de PC.

**Salida 1: desinstalar antes** (la más sencilla). Se borran los datos guardados de la app en esas gafas.

```
adb uninstall org.gamejam.plantillaxr
```

Después se vuelve a ejecutar desde Godot. Si cada grupo cambia `package/unique_name` en el preset (por ejemplo `org.gamejam.grupo3`), sus apps no chocan con las de otros grupos.

**Salida 2: el mismo keystore de depuración en todos los PCs.**
1. Copiar un `debug.keystore` (siempre el mismo) a cada PC.
2. En Godot: *Editor › Configuración del editor › Exportar › Android*:
   - **Debug Keystore:** ruta al fichero.
   - **Debug Keystore User:** `androiddebugkey`.
   - **Debug Keystore Pass:** `android`, la clave por defecto de Godot.
3. Hacerlo en todos los PCs y desinstalar una última vez la app de las gafas.

El keystore **no se sube al repo**: aunque el de depuración no es secreto, es un fichero de firma y conviene repartirlo aparte (USB, carpeta compartida del aula).

- **La app se cierra nada más abrirla en las gafas:** revisar que `xr/openxr/foveation_eye_tracked` siga en `false`.
- **`adb devices` sale vacío:** cambiar el cable (algunos solo cargan) o volver a aceptar el aviso en las gafas.
- **Error de Java al exportar:** la ruta del Java SDK en Godot debe apuntar a la carpeta del JDK, no a `bin`.
