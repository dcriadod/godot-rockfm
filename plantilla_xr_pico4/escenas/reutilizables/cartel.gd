@tool
class_name Cartel
extends Node3D
## Cartel 3D con texto. Arrastra "cartel.tscn" a tu escena y cambia el texto
## en el Inspector: se actualiza al momento, también en el editor (@tool).

@export_multiline var texto: String = "ESCAPE":
	set(valor):
		texto = valor
		_actualizar()

@export var tamano_letra: int = 64:
	set(valor):
		tamano_letra = valor
		_actualizar()

@export var color_texto: Color = Color.WHITE:
	set(valor):
		color_texto = valor
		_actualizar()

@export var color_fondo: Color = Color(0.1, 0.1, 0.12):
	set(valor):
		color_fondo = valor
		_actualizar()

## Ancho y alto del panel en metros.
@export var tamano: Vector2 = Vector2(1.2, 0.5):
	set(valor):
		tamano = valor
		_actualizar()

## Si está activado, el cartel lleva un poste hasta el suelo.
@export var con_poste: bool = false:
	set(valor):
		con_poste = valor
		_actualizar()

## Largo del poste (en metros) por debajo del panel.
@export var altura_poste: float = 1.2:
	set(valor):
		altura_poste = valor
		_actualizar()


func _ready() -> void:
	_actualizar()


func _actualizar() -> void:
	# Los setters se llaman antes de que existan los hijos: esperamos.
	if not is_node_ready():
		return
	$Texto.text = texto
	$Texto.font_size = tamano_letra
	$Texto.modulate = color_texto
	$Texto.width = tamano.x * 0.9 / $Texto.pixel_size
	$Texto.position.z = 0.03
	$Panel/Malla.mesh.size = Vector3(tamano.x, tamano.y, 0.05)
	$Panel/Malla.mesh.material.albedo_color = color_fondo
	$Panel/Colision.shape.size = Vector3(tamano.x, tamano.y, 0.05)
	$Poste.visible = con_poste
	$Poste.position.y = -(tamano.y + altura_poste) / 2.0
	$Poste.mesh.height = maxf(altura_poste, 0.01)
