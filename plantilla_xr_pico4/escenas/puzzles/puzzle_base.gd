class_name PuzzleBase
extends Node3D
## Base de todos los puzzles encadenables.
##
## Cada equipo hace su puzzle con *Escena > Nueva escena heredada* de
## puzzle_base.tscn. La sala (suelo, paredes y puertas) ya viene hecha:
## solo hay que meter el puzzle dentro y llamar a completar() cuando se
## resuelva. Eso abre la puerta de salida y deja pasar a la sala siguiente.
##
## Si le ponéis un script propio, tiene que empezar por "extends PuzzleBase"
## y, si usa _ready(), llamar a super() al principio.

## El jugador ha cruzado la puerta de entrada.
signal jugador_entro
## El puzzle se ha resuelto y la puerta de salida se ha abierto.
signal completado

## Si está activado, la puerta de entrada se cierra cuando el jugador entra,
## así no puede volver atrás.
@export var cerrar_entrada_al_entrar: bool = true

## true cuando ya se ha llamado a completar().
var esta_completado: bool = false

@onready var sala: Sala = $Sala
@onready var puerta_entrada: Puerta = $Sala/PuertaEntrada
@onready var puerta_salida: Puerta = $Sala/PuertaSalida


func _ready() -> void:
	$Sala/ZonaEntrada.jugador_entro.connect(_on_zona_entrada_jugador_entro)


## Da el puzzle por resuelto y abre la puerta de salida.
func completar() -> void:
	if esta_completado:
		return
	esta_completado = true
	puerta_salida.abrir()
	completado.emit()


func _on_zona_entrada_jugador_entro() -> void:
	if cerrar_entrada_al_entrar:
		puerta_entrada.cerrar()
	jugador_entro.emit()
