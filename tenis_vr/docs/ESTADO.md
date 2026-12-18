# Estado del proyecto: Tenis VR

## Qué es
Juego de tenis en VR para Pico 4 (Godot 4.8), con el mismo esqueleto que el juego de gladiadores
y la plantilla del profesor (`StartXR`, preset "Pico 4", mapa de acciones, XR Tools 4.5.2, OpenXR Vendors).

## Controles
| Acción | Mando |
|---|---|
| Moverse (adelante, atrás, izquierda, derecha) | Joystick izquierdo |
| Girar (a saltos o suave, en el menú) | Joystick derecho |
| Golpear | Mover la raqueta (siempre bien puesta en la mano) |
| Raqueta a la mano | B / Y |
| Soltar la raqueta | Grip dos veces seguidas |
| Recoger la raqueta del suelo | Acercar la mano y grip |
| Sacar | Al sacar, la bola está en la mano libre: súbela y suelta con el gatillo; golpéala |
| Practicar saque (entrenamiento) | Gatillo de la mano libre |
| Pausa | Botón de menú |
| Menús | Tocar los botones con la raqueta o la mano |

## Qué hay
- **Física de la bola** (`scripts/ball_physics.gd`): gravedad, rozamiento del aire, efecto Magnus (liftado y cortado),
  bote en tierra batida con restitución 0,76 y fricción que cambia el giro, choque con la red y con la cinta.
- **Golpe** (`scripts/ball.gd`): barrido entre fotogramas contra el plano de las cuerdas, choque con masas reales,
  el roce de las cuerdas da efecto. Ayuda al apuntar opcional (corrige el ángulo para que caiga dentro).
- **Reglas** (`scripts/match.gd`): dos saques, let, falta, doble falta, cuadro correcto deuce/ventaja, la línea es
  buena, doble bote, red, no se puede restar de volea, 15-30-40, iguales y ventaja, juegos, sets, tie-break a 7,
  partido a 1 o al mejor de 3 sets, cambio de saque. Estadísticas al final.
- **Rival** (`scripts/rival.gd`): tres niveles (Marco, Bruno, Viktor). Predice la trayectoria con la misma física,
  calcula si llega con su aceleración y velocidad máximas, corre o trota según el tiempo que le sobre, hace el
  "split step", elige derecha o revés, se coloca, prepara el golpe a tiempo, apunta lejos de ti, deja pasar bolas
  que van fuera y comete errores según el nivel y lo forzado del golpe. Saca con lanzamiento real.
- **Estadio** (`scripts/stadium.gd`): pista ITF de tierra batida, red con caída, juez de silla que sigue la bola,
  público que aplaude y se calla antes del saque, marcador con radar de saque, marcas de bote y "ojo de halcón".
- **Entrenamiento** (`scripts/ball_machine.gd`): máquina lanzapelotas, dianas con puntos y práctica de saque.
- **Colocación automática** entre puntos (con fundido a negro) y ajustes guardados (`scripts/tennis.gd`).

## Ayudas para que sea más fácil
- Contacto permisivo: la zona de las cuerdas tiene margen y, si la bola pasa a menos de 32 cm de la cabeza
  de la raqueta acercándose, cuenta como golpe (`NEAR_HIT` en `ball.gd`).
- Bola lenta (opción del menú, activada por defecto): golpes del rival, saques y máquina al 70 %.
- Indicador de bote: aro en el suelo donde va a caer la bola (amarillo si viene a tu campo).
- Lanzamiento del saque siempre recto hacia arriba y por delante de la cabeza; con ayuda, el saque
  se corrige hacia el cuadro correcto.

## Herramientas
- `tools/bake_players.gd`: hornea los tenistas y el juez desde el modelo CC0 de Quaternius (`assets_src/ubc`).
- `tools/bake_tennis_sfx.gd`: genera todos los sonidos por síntesis.
- `tools/run_checks.ps1 [-SkipExport] [-SkipShots]`: prueba de humo, capturas y APK (`%TEMP%\tenis_checks.txt`).

## Probado
- PC (Windows), sin gafas: prueba de humo completa (física, reglas, marcador, raqueta, menú, peloteo y saque del rival).
- Gafas: **pendiente**.

## Pendiente / ideas
- Ajustar en las gafas el ángulo de la raqueta (hay opción en el menú) y la fuerza de los golpes.
- No hay cambio de lado de pista (siempre juegas en el mismo campo, más cómodo en VR).
- El público usa los mismos impostores del juego de gladiadores (túnicas de colores).
