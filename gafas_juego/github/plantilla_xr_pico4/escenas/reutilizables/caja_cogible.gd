@tool
extends XRToolsPickable
## Caja que se puede coger con el botón de agarre (grip).
## Hereda de XRToolsPickable, así que tiene todo lo de XR Tools
## (señales picked_up, dropped...) y además color y tamaño propios.

@export var color: Color = Color(0.9, 0.3, 0.2):
	set(valor):
		color = valor
		_actualizar()

@export var tamano: float = 0.1:
	set(valor):
		tamano = valor
		_actualizar()

## Nombre que identifica la caja en los puzzles (se añade como grupo de Godot).
## Un Receptor con la misma "clave" la reconoce como correcta.
@export var clave: String = ""


func _ready() -> void:
	super()
	if not clave.is_empty() and not Engine.is_editor_hint():
		add_to_group(clave)
	_actualizar()


func _actualizar() -> void:
	if not is_node_ready():
		return
	$Malla.mesh.size = Vector3.ONE * tamano
	$Malla.mesh.material.albedo_color = color
	# Una cara de caja por lado, sea cual sea el tamaño.
	$Malla.mesh.material.uv1_scale = Vector3.ONE / maxf(tamano, 0.01)
	$CollisionShape3D.shape.size = Vector3.ONE * tamano
	mass = tamano * 10.0
