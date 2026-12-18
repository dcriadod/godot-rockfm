extends PuzzleBase
## Puzzle de ejemplo: dejar cada caja en su pedestal y pulsar ABRIR.
##
## Es una escena heredada de puzzle_base.tscn. Lo único propio es lo que hay
## dentro de la sala (mesa, cajas, receptores, botón y carteles) y este script,
## que activa el botón al resolver los receptores y llama a completar() al
## pulsarlo.

const TEXTO_PENDIENTE := "Resuelve el puzzle de las cajas para activar el botón"
const TEXTO_RESUELTO := "¡Correcto! Pulsa ABRIR con el dedo"

## Texto del cartel grande que hay encima de la puerta de salida.
@export var titulo: String = "ESCAPE"


func _ready() -> void:
	super()
	$Titulo.texto = titulo


func _on_puzzle_receptores_resuelto() -> void:
	# Todas las cajas en su sitio: se enciende el botón ABRIR.
	$Boton.activo = true
	_pintar_cartel_boton(TEXTO_RESUELTO, Color(0.1, 0.45, 0.15))


func _on_puzzle_receptores_deshecho() -> void:
	# Si quitan una caja antes de pulsar, el botón se vuelve a apagar.
	if esta_completado:
		return
	$Boton.activo = false
	_pintar_cartel_boton(TEXTO_PENDIENTE, Color(0.15, 0.25, 0.45))


func _on_boton_pulsado() -> void:
	completar()
	_pintar_cartel_boton("¡Puerta abierta!", Color(0.1, 0.45, 0.15))


func _pintar_cartel_boton(texto: String, fondo: Color) -> void:
	var cartel: Cartel = $CartelBoton
	cartel.texto = texto
	cartel.color_fondo = fondo
