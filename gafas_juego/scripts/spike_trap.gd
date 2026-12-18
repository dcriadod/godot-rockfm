class_name SpikeTrap
extends Node3D
## Trampa de pinchos en el suelo de la arena. Cada pocos segundos avisa (los pinchos asoman y
## suenan) y luego salen de golpe: hieren a quien esté encima, gladiadores o jugador.
## Lanzar a un enemigo encima cuando están fuera es la gracia.

const HALF := 0.85  # media anchura de la rejilla (m)
const SPIKE_H := 0.55

var _spikes: Node3D
var _state := "idle"
var _t := 0.0
var _wait := randf_range(4.0, 9.0)
var _hit := {}  # cosas ya heridas en esta salida


func _ready() -> void:
	var grate := MeshInstance3D.new()
	var pieces := [[BodyBuilder.box(Vector3(HALF * 2 + 0.1, 0.03, HALF * 2 + 0.1)), BodyBuilder.at(Vector3(0, 0.012, 0)), Color(0.16, 0.15, 0.14)]]
	for i in 7:
		var o := -HALF + 0.1 + i * (HALF * 2 - 0.2) / 6.0
		pieces.append([BodyBuilder.box(Vector3(HALF * 2, 0.02, 0.03)), BodyBuilder.at(Vector3(0, 0.035, o)), Color(0.32, 0.3, 0.28)])
	grate.mesh = BodyBuilder.merge(pieces)
	var iron := StandardMaterial3D.new()
	iron.vertex_color_use_as_albedo = true
	iron.vertex_color_is_srgb = true
	iron.roughness = 0.6
	iron.metallic = 0.7
	grate.material_override = iron
	grate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grate)

	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.035
	cone.height = SPIKE_H
	cone.radial_segments = 6
	cone.rings = 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cone
	var n := 6
	mm.instance_count = n * n
	for x in n:
		for z in n:
			var p := Vector3(-HALF + 0.14 + x * (HALF * 2 - 0.28) / (n - 1), SPIKE_H / 2, -HALF + 0.14 + z * (HALF * 2 - 0.28) / (n - 1))
			mm.set_instance_transform(x * n + z, Transform3D(Basis(), p))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = Mats.plain(Color(0.55, 0.55, 0.58), 0.35, 0.9)
	_spikes = Node3D.new()
	_spikes.add_child(mmi)
	_spikes.position.y = -SPIKE_H - 0.02
	add_child(_spikes)


func _physics_process(delta: float) -> void:
	_t += delta
	match _state:
		"idle":
			if _t >= _wait:
				_go("warn")
				Sfx.play("click", global_position, 4.0, 0.6)
		"warn":
			# asoman y tiemblan: aviso para el jugador
			_spikes.position.y = -SPIKE_H + 0.06 + sin(_t * 60.0) * 0.01
			if _t >= 1.0:
				_go("up")
				_hit.clear()
				Sfx.play("stab", global_position, 4.0, 0.6)
		"up":
			_spikes.position.y = move_toward(_spikes.position.y, 0.0, delta * 12.0)
			_hurt_things()
			if _t >= 1.4:
				_go("down")
		"down":
			_spikes.position.y = move_toward(_spikes.position.y, -SPIKE_H - 0.02, delta * 1.5)
			if _spikes.position.y <= -SPIKE_H - 0.01:
				_go("idle")
				_wait = randf_range(5.0, 10.0)


func _go(s: String) -> void:
	_state = s
	_t = 0.0


func is_up() -> bool:
	return _state == "up"


func contains(p: Vector3) -> bool:
	var l := to_local(p)
	return absf(l.x) < HALF and absf(l.z) < HALF


func _hurt_things() -> void:
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as Enemy
		if e == null or not e.alive or _hit.has(e) or not contains(e.global_position):
			continue
		if e.global_position.y > 0.5:
			continue  # va por el aire
		_hit[e] = true
		var leg: String = ["leg_l", "leg_r"].pick_random()
		var at := e.global_position + Vector3.UP * 0.4
		e.take_hit(e.parts[leg].hitbox, 70.0, at, Vector3.UP, 3.0, true, false)
		if e.alive:
			e.take_hit(e.parts["torso"].hitbox, 45.0, at + Vector3.UP * 0.6, Vector3.UP, 5.0, false, false)
		Gore.blood_burst(at, Vector3.UP, 40, 4.0)
		Game.crowd("big")
	var player := Game.player
	if player and not _hit.has(player) and contains(player.head_position()):
		_hit[player] = true
		player.take_damage(15.0)
