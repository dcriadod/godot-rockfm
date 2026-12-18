@tool
class_name Receptor
extends Node3D
## Pedestal donde se deja una caja (cualquier objeto cogible). Comprueba si
## la caja colocada es la que espera según su "clave" (un grupo de Godot).
##
## La luz de delante se pone verde si la caja es la correcta, roja si no lo es
## y se apaga si está vacío. Ponlo dentro de un PuzzleReceptores para saber
## cuándo están todos bien.

## Se emite cada vez que cambia lo que hay encima (correcto = la caja buena).
signal cambiado(correcto: bool)

const COLOR_APAGADO := Color(0.08, 0.08, 0.08)
const COLOR_BIEN := Color(0.1, 0.9, 0.2)
const COLOR_MAL := Color(0.95, 0.15, 0.1)

## Grupo que debe tener la caja correcta (en caja_cogible.tscn: "clave").
@export var clave: String = "rojo"

## Color de la placa de arriba. Úsalo como pista (o déjalo gris para que
## haya que adivinarlo).
@export var color_placa: Color = Color(0.5, 0.5, 0.52):
	set(valor):
		color_placa = valor
		_actualizar()

## Altura del pedestal en metros.
@export var altura: float = 0.9:
	set(valor):
		altura = valor
		_actualizar()

## Texto pequeño en la parte delantera (vacío = sin texto).
@export var etiqueta: String = "":
	set(valor):
		etiqueta = valor
		_actualizar()

## true si ahora mismo tiene encima la caja correcta.
var es_correcto: bool = false

var _objeto_anterior: Node3D = null


func _ready() -> void:
	_actualizar()
	_pintar_luz(COLOR_APAGADO)


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return
	# Miramos qué tiene la SnapZone en cada frame: así da igual si la caja
	# llega soltándola o si una mano la saca.
	var objeto: Node3D = $SnapZone.picked_up_object
	if not is_instance_valid(objeto):
		objeto = null
	if objeto == _objeto_anterior:
		return
	_objeto_anterior = objeto
	es_correcto = objeto != null and objeto.is_in_group(clave)
	if objeto == null:
		_pintar_luz(COLOR_APAGADO)
	elif es_correcto:
		_pintar_luz(COLOR_BIEN)
	else:
		_pintar_luz(COLOR_MAL)
	cambiado.emit(es_correcto)


func _pintar_luz(c: Color) -> void:
	var mat: StandardMaterial3D = $Luz.mesh.material
	mat.albedo_color = c
	mat.emission = c


func _actualizar() -> void:
	if not is_node_ready():
		return
	$Pedestal/Malla.mesh.size = Vector3(0.24, altura, 0.24)
	$Pedestal/Malla.position.y = altura / 2.0
	$Pedestal/Colision.shape.size = Vector3(0.24, altura, 0.24)
	$Pedestal/Colision.position.y = altura / 2.0
	$Placa.position.y = altura + 0.01
	$Placa.mesh.material.albedo_color = color_placa
	$Luz.position = Vector3(0, altura - 0.06, 0.121)
	# La caja se coloca centrada justo encima de la placa (cajas de 12 cm).
	$SnapZone.position.y = altura + 0.08
	$Etiqueta.text = etiqueta
	$Etiqueta.position = Vector3(0, altura - 0.16, 0.121)
