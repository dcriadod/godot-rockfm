class_name Menu3D
extends Node3D
## Panel de menú en el mundo. Cada botón se pulsa tocándolo con la raqueta o con cualquier mano.
## Funciona también con el juego en pausa.

signal pressed(id: String)

const BTN_SIZE := Vector3(1.5, 0.14, 0.06)
const GAP := 0.17

var _buttons: Array = []  # [{id, node, label, mesh}]
var _title: Label3D
var _cool := 0.0
var _hover := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_title = Label3D.new()
	_title.font_size = 96
	_title.pixel_size = 0.0035
	_title.outline_size = 18
	_title.modulate = Color(1, 0.9, 0.4)
	add_child(_title)


## items: [[id, texto], ...]
func show_items(title: String, items: Array) -> void:
	for b in _buttons:
		(b.node as Node3D).queue_free()
	_buttons.clear()
	_title.text = title
	var top := (items.size() - 1) * GAP * 0.5
	_title.position = Vector3(0, top + 0.32, 0)
	for i in items.size():
		var node := Node3D.new()
		node.position = Vector3(0, top - i * GAP, 0)
		add_child(node)
		var mi := MeshInstance3D.new()
		mi.mesh = BodyBuilder.box(BTN_SIZE)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.12, 0.3, 0.2)
		m.roughness = 0.6
		mi.material_override = m
		node.add_child(mi)
		var l := Label3D.new()
		l.text = items[i][1]
		l.font_size = 56
		l.pixel_size = 0.0025
		l.outline_size = 8
		l.position = Vector3(0, 0, BTN_SIZE.z * 0.5 + 0.005)
		node.add_child(l)
		_buttons.append({"id": items[i][0], "node": node, "label": l, "mat": m})
	visible = true


func set_text(id: String, text: String) -> void:
	for b in _buttons:
		if b.id == id:
			(b.label as Label3D).text = text


func close() -> void:
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	_cool -= delta
	var pokers: Array[Vector3] = []
	for r in get_tree().get_nodes_in_group("rackets"):
		var rk := r as Racket
		if rk and rk.is_held():
			pokers.append(rk.global_transform * Racket.HEAD_CENTER)
	for p in get_tree().get_nodes_in_group("player"):
		for hand in ["ManoIzquierda", "ManoDerecha"]:
			var c := (p as Node).get_node_or_null(hand) as Node3D
			if c:
				pokers.append(c.global_position + c.global_basis * Vector3(0, 0, -0.08))
	for b in _buttons:
		var node := b.node as Node3D
		var local_hit := false
		for q in pokers:
			var l := node.to_local(q)
			if absf(l.x) < BTN_SIZE.x * 0.5 + 0.05 and absf(l.y) < BTN_SIZE.y * 0.5 + 0.04 and absf(l.z) < 0.14:
				local_hit = true
				break
		(b.mat as StandardMaterial3D).albedo_color = Color(0.25, 0.55, 0.35) if local_hit else Color(0.12, 0.3, 0.2)
		var was: bool = _hover.get(b.id, false)
		if local_hit and not was and _cool <= 0.0:
			_cool = 0.35
			Sfx.play("click", node.global_position)
			pressed.emit(b.id)
		_hover[b.id] = local_hit
