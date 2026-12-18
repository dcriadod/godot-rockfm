@tool
class_name Boton
extends Node3D
## Botón de pedestal que se pulsa con el dedo índice.
## Conecta la señal "pulsado" a lo que quieras (abrir una puerta,
## encender una luz, sumar puntos...).

signal pulsado
signal soltado

@export var color: Color = Color(0.85, 0.1, 0.1):
	set(valor):
		color = valor
		_actualizar()

## Texto pequeño que aparece delante del botón (vacío = sin texto).
@export var etiqueta: String = "":
	set(valor):
		etiqueta = valor
		_actualizar()

## Altura del pedestal en metros (a la altura de la mano, ~1 m).
@export var altura: float = 1.0:
	set(valor):
		altura = valor
		_actualizar()

## Si está desactivado se ve gris y pulsarlo no hace nada (útil para
## activarlo al resolver un puzzle).
@export var activo: bool = true:
	set(valor):
		activo = valor
		_actualizar()


func _ready() -> void:
	_actualizar()


func _actualizar() -> void:
	if not is_node_ready():
		return
	$Pedestal/Malla.mesh.height = altura
	$Pedestal/Malla.position.y = altura / 2.0
	$Pedestal/Colision.shape.size = Vector3(0.2, altura, 0.2)
	$Pedestal/Colision.position.y = altura / 2.0
	$Pulsador.position.y = altura + 0.02
	var c := color if activo else Color(0.35, 0.35, 0.35)
	$Pulsador.mesh.material.albedo_color = c
	$Pulsador.mesh.material.emission = c
	$Pulsador.mesh.material.emission_enabled = activo
	$AreaBoton.position.y = altura + 0.04
	$Etiqueta.text = etiqueta
	$Etiqueta.position = Vector3(0, altura - 0.08, 0.101)


func _on_area_boton_button_pressed(_boton) -> void:
	if activo:
		pulsado.emit()


func _on_area_boton_button_released(_boton) -> void:
	if activo:
		soltado.emit()
