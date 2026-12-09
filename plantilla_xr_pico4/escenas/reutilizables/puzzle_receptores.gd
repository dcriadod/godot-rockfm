class_name PuzzleReceptores
extends Node3D
## Agrupa varios Receptor (ponlos como hijos de este nodo). Cuando todos
## tienen su caja correcta emite "resuelto"; si después se quita alguna,
## emite "deshecho".

signal resuelto
signal deshecho

## true mientras todos los receptores tienen la caja correcta.
var esta_resuelto: bool = false

var _receptores: Array[Receptor] = []


func _ready() -> void:
	for hijo in get_children():
		if hijo is Receptor:
			_receptores.append(hijo)
			hijo.cambiado.connect(_on_receptor_cambiado)
	if _receptores.is_empty():
		push_warning("PuzzleReceptores sin receptores hijos: no hará nada.")


func _on_receptor_cambiado(_correcto: bool) -> void:
	var todos := _receptores.all(func(r: Receptor) -> bool: return r.es_correcto)
	if todos and not esta_resuelto:
		esta_resuelto = true
		resuelto.emit()
	elif not todos and esta_resuelto:
		esta_resuelto = false
		deshecho.emit()
