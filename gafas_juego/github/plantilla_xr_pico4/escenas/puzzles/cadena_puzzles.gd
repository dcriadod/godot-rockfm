@tool
class_name CadenaPuzzles
extends Node3D
## Coloca sus hijos uno detrás de otro, en el orden del árbol de escena.
##
## - Si el hijo tiene un nodo "Sala" (un puzzle heredado de puzzle_base.tscn),
##   lo mueve para que su "Entrada" coincida con la "Salida" del anterior.
## - Si es un Node3D normal (por ejemplo, la zona final), pone su origen en la
##   salida del anterior, mirando hacia -Z.
##
## El primer hijo empieza en el origen de la cadena. Para cambiar el orden,
## arrastra los hijos en el árbol. No muevas los hijos a mano: la cadena los
## vuelve a colocar al abrir la escena y al cambiar el tamaño de una sala.

## Se emite cuando el último puzzle de la cadena se completa.
signal todos_completados


func _ready() -> void:
	child_order_changed.connect(colocar)
	colocar()
	if Engine.is_editor_hint():
		return
	for puzzle in _puzzles():
		puzzle.completado.connect(_on_puzzle_completado)


## Recoloca todos los hijos. Se llama sola; no hace falta usarla a mano.
func colocar() -> void:
	if not is_node_ready():
		return
	var siguiente := Transform3D.IDENTITY
	for hijo in get_children():
		if not hijo is Node3D:
			continue
		var sala := hijo.get_node_or_null("Sala") as Sala
		if sala == null:
			hijo.transform = siguiente
			continue
		if not sala.cambiada.is_connected(colocar):
			sala.cambiada.connect(colocar)
		var entrada: Transform3D = sala.transform * sala.transform_entrada()
		var salida: Transform3D = sala.transform * sala.transform_salida()
		hijo.transform = siguiente * entrada.affine_inverse()
		siguiente = hijo.transform * salida


func _puzzles() -> Array[PuzzleBase]:
	var lista: Array[PuzzleBase] = []
	for hijo in get_children():
		if hijo is PuzzleBase:
			lista.append(hijo)
	return lista


func _on_puzzle_completado() -> void:
	if _puzzles().all(func(p: PuzzleBase) -> bool: return p.esta_completado):
		todos_completados.emit()
