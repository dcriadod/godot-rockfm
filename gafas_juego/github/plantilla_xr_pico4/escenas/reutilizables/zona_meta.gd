@tool
class_name ZonaMeta
extends Area3D
## Zona invisible que detecta cuando el jugador entra en ella.
## Úsala para la salida de un escape room, una trampa, un checkpoint...

signal jugador_entro
signal jugador_salio

## Tamaño de la zona en metros.
@export var tamano: Vector3 = Vector3(2, 2, 2):
	set(valor):
		tamano = valor
		_actualizar()

## Si está activado, la zona se ve (verde translúcido) también al jugar.
@export var visible_en_juego: bool = false:
	set(valor):
		visible_en_juego = valor
		_actualizar()

## Si está activado, solo avisa la primera vez.
@export var solo_una_vez: bool = true

var _ya_avisado := false


func _ready() -> void:
	_actualizar()
	if Engine.is_editor_hint():
		return
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _actualizar() -> void:
	if not is_node_ready():
		return
	$Colision.shape.size = tamano
	$Malla.mesh.size = tamano
	$Malla.visible = Engine.is_editor_hint() or visible_en_juego


func _on_body_entered(cuerpo: Node3D) -> void:
	if not cuerpo.is_in_group("player_body"):
		return
	if solo_una_vez and _ya_avisado:
		return
	_ya_avisado = true
	jugador_entro.emit()


func _on_body_exited(cuerpo: Node3D) -> void:
	if cuerpo.is_in_group("player_body"):
		jugador_salio.emit()
