@tool
class_name Puerta
extends Node3D
## Puerta que gira sobre una bisagra (el origen de la escena es la bisagra).
## Llama a abrir(), cerrar() o alternar() desde otro script o
## conecta una señal (por ejemplo, la de un Boton) a esos métodos.

signal abierta
signal cerrada

@export var ancho: float = 1.0:
	set(valor):
		ancho = valor
		_actualizar()

@export var alto: float = 2.1:
	set(valor):
		alto = valor
		_actualizar()

@export var color: Color = Color(0.45, 0.3, 0.18):
	set(valor):
		color = valor
		_actualizar()

## Grados que gira al abrirse (negativo = hacia el otro lado).
@export var angulo_apertura: float = 100.0

## Segundos que tarda en abrirse o cerrarse.
@export var duracion: float = 1.0

## Si está activada, la puerta empieza abierta.
@export var empieza_abierta: bool = false

var esta_abierta: bool = false
var _tween: Tween


func _ready() -> void:
	_actualizar()
	if empieza_abierta and not Engine.is_editor_hint():
		esta_abierta = true
		$Hoja.rotation_degrees.y = angulo_apertura


func abrir() -> void:
	if esta_abierta:
		return
	esta_abierta = true
	_mover_a(angulo_apertura)
	abierta.emit()


func cerrar() -> void:
	if not esta_abierta:
		return
	esta_abierta = false
	_mover_a(0.0)
	cerrada.emit()


func alternar() -> void:
	if esta_abierta:
		cerrar()
	else:
		abrir()


func _mover_a(angulo: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property($Hoja, "rotation_degrees:y", angulo, duracion)


func _actualizar() -> void:
	if not is_node_ready():
		return
	var tamano := Vector3(ancho, alto, 0.06)
	$Hoja/Malla.mesh.size = tamano
	$Hoja/Malla.mesh.material.albedo_color = color
	$Hoja/Colision.shape.size = tamano
	$Hoja/Malla.position = Vector3(ancho / 2.0, alto / 2.0, 0)
	$Hoja/Colision.position = $Hoja/Malla.position
	$Hoja/Pomo.position = Vector3(ancho - 0.1, alto * 0.48, 0.06)
