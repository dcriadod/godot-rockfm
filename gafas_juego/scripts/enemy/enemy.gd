class_name Enemy
extends CharacterBody3D
## Mercenario de la facción ficticia "Escorpión Negro". Cuerpo por partes golpeables y amputables.

signal died(enemy: Enemy)

enum Kind { MELEE, GUNNER }

const GRAVITY := 20.0
const HITBOX_LAYER := 128

## Mallas compartidas entre todos los enemigos del mismo tipo: "kind:parte" -> ArrayMesh
static var _mesh_cache := {}
static var _material: StandardMaterial3D

@export var kind: Kind = Kind.MELEE
@export var max_hp := 100.0
@export var speed := 2.2

var hp := 100.0
var alive := true
var parts := {}  # nombre -> {pivot, visual, hitbox, hp, severed, severable}

var _visual: Node3D
var _t := randf() * 10.0
var _attack_cd := 1.0
var _swing := -1.0
var _aim := -1.0
var _stagger := 0.0
var _laser: MeshInstance3D
var _muzzle: Marker3D


func _ready() -> void:
	hp = max_hp
	collision_layer = 2
	collision_mask = 1
	add_to_group("enemies")
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.875
	add_child(cs)
	_build_body()


# ---------------------------------------------------------------- construcción

static func _get_material() -> StandardMaterial3D:
	if _material == null:
		_material = Mats.fabric(Color.WHITE).duplicate()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
	return _material


func _palette() -> Dictionary:
	if kind == Kind.GUNNER:
		return {
			"shirt": Color(0.30, 0.32, 0.35), "pants": Color(0.22, 0.23, 0.26),
			"vest": Color(0.10, 0.12, 0.16), "band": Color(0.75, 0.08, 0.06),
		}
	return {
		"shirt": Color(0.48, 0.40, 0.30), "pants": Color(0.34, 0.29, 0.22),
		"vest": Color(0.12, 0.11, 0.10), "band": Color(0.75, 0.08, 0.06),
	}


func _part_pieces(pname: String) -> Array:
	var B := BodyBuilder
	var c := _palette()
	var black := Color(0.05, 0.05, 0.055)
	var boot := Color(0.12, 0.09, 0.07)
	var glove := Color(0.08, 0.08, 0.08)
	match pname:
		"head":
			return [
				[B.capsule(0.06, 0.12), B.at(Vector3(0, 0.02, 0)), black],  # cuello
				[B.sphere(0.11), B.at(Vector3(0, 0.13, 0), Vector3.ZERO, Vector3(0.95, 1.12, 1.0)), black],
				[B.sphere(0.132, 14, true), B.at(Vector3(0, 0.15, 0.005)), c.vest],  # casco
				[B.box(Vector3(0.27, 0.018, 0.29)), B.at(Vector3(0, 0.152, 0.005)), c.vest],  # ala del casco
				[B.box(Vector3(0.17, 0.045, 0.05)), B.at(Vector3(0, 0.135, -0.085)), Color(0.9, 0.1, 0.05)],
				[B.box(Vector3(0.2, 0.02, 0.03)), B.at(Vector3(0, 0.135, -0.07)), black],  # correa gafas
			]
		"torso":
			return [
				[B.box(Vector3(0.36, 0.14, 0.22)), B.at(Vector3(0, 0.96, 0)), c.pants],  # cadera
				[B.box(Vector3(0.38, 0.06, 0.235)), B.at(Vector3(0, 1.04, 0)), black],  # cinturón
				[B.box(Vector3(0.36, 0.26, 0.21)), B.at(Vector3(0, 1.18, 0)), c.shirt],
				[B.box(Vector3(0.44, 0.26, 0.24)), B.at(Vector3(0, 1.4, 0)), c.shirt],  # pecho
				[B.box(Vector3(0.42, 0.4, 0.28)), B.at(Vector3(0, 1.28, 0)), c.vest],  # chaleco
				[B.box(Vector3(0.09, 0.12, 0.05)), B.at(Vector3(-0.12, 1.2, -0.16)), c.vest.lightened(0.1)],
				[B.box(Vector3(0.09, 0.12, 0.05)), B.at(Vector3(0.0, 1.2, -0.16)), c.vest.lightened(0.1)],
				[B.box(Vector3(0.09, 0.12, 0.05)), B.at(Vector3(0.12, 1.2, -0.16)), c.vest.lightened(0.1)],
				[B.box(Vector3(0.3, 0.32, 0.1)), B.at(Vector3(0, 1.3, 0.18)), c.vest.darkened(0.2)],  # mochila
				[B.sphere(0.075), B.at(Vector3(-0.22, 1.48, 0)), c.vest],  # hombreras
				[B.sphere(0.075), B.at(Vector3(0.22, 1.48, 0)), c.vest],
			]
		"arm_l", "arm_r":
			var pieces := [
				[B.capsule(0.055, 0.32), B.at(Vector3(0, -0.15, 0)), c.shirt],
				[B.capsule(0.05, 0.3), B.at(Vector3(0, -0.42, 0)), c.shirt],
				[B.sphere(0.052), B.at(Vector3(0, -0.6, 0), Vector3.ZERO, Vector3(1, 1.2, 1)), glove],
			]
			if pname == "arm_l":
				pieces.append([B.cylinder(0.062, 0.05), B.at(Vector3(0, -0.12, 0)), c.band])
			else:
				pieces.append_array(_weapon_pieces())
			return pieces
		"leg_l", "leg_r":
			return [
				[B.capsule(0.08, 0.5), B.at(Vector3(0, -0.22, 0)), c.pants],
				[B.capsule(0.066, 0.46), B.at(Vector3(0, -0.6, 0)), c.pants],
				[B.sphere(0.07), B.at(Vector3(0, -0.45, -0.035)), c.vest],  # rodillera
				[B.box(Vector3(0.12, 0.12, 0.26)), B.at(Vector3(0, -0.84, -0.04)), boot],
			]
	return []


## Arma en la mano derecha. Apunta hacia -Y del brazo (hacia delante al levantarlo).
func _weapon_pieces() -> Array:
	var B := BodyBuilder
	var black := Color(0.06, 0.06, 0.065)
	if kind == Kind.GUNNER:
		return [
			[B.box(Vector3(0.05, 0.42, 0.08)), B.at(Vector3(0, -0.8, -0.04)), black],
			[B.cylinder(0.012, 0.2), B.at(Vector3(0, -1.1, -0.06)), black],
			[B.box(Vector3(0.035, 0.07, 0.14)), B.at(Vector3(0, -0.72, 0.06)), black],  # cargador
			[B.box(Vector3(0.045, 0.2, 0.07)), B.at(Vector3(0, -0.5, -0.02)), Color(0.18, 0.13, 0.08)],
		]
	return [
		[B.box(Vector3(0.03, 0.12, 0.035)), B.at(Vector3(0, -0.66, 0)), black],  # mango
		[B.box(Vector3(0.07, 0.015, 0.04)), B.at(Vector3(0, -0.72, 0)), black],  # guarda
		[B.box(Vector3(0.006, 0.3, 0.045)), B.at(Vector3(0, -0.88, -0.005)), Color(0.78, 0.8, 0.82)],
	]


func _get_mesh(pname: String) -> ArrayMesh:
	var key := "%d:%s" % [kind, pname]
	if not _mesh_cache.has(key):
		_mesh_cache[key] = BodyBuilder.merge(_part_pieces(pname))
	return _mesh_cache[key]


func _add_part(pname: String, pivot_pos: Vector3, shape: Shape3D, shape_pos: Vector3,
		part_hp: float, mult: float, severable: bool) -> void:
	var pivot := Node3D.new()
	pivot.name = pname
	pivot.position = pivot_pos
	_visual.add_child(pivot)
	var mi := MeshInstance3D.new()
	mi.mesh = _get_mesh(pname)
	mi.material_override = _get_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(mi)
	var hb := Hitbox.new()
	hb.enemy = self
	hb.part_name = pname
	hb.damage_mult = mult
	hb.collision_layer = HITBOX_LAYER
	hb.collision_mask = 0
	hb.monitoring = false
	hb.position = shape_pos
	var cs := CollisionShape3D.new()
	cs.shape = shape
	hb.add_child(cs)
	pivot.add_child(hb)
	parts[pname] = {
		"pivot": pivot, "visual": mi, "hitbox": hb, "hp": part_hp,
		"severed": false, "severable": severable,
	}


func _build_body() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)

	var head_shape := SphereShape3D.new()
	head_shape.radius = 0.14
	_add_part("head", Vector3(0, 1.56, 0), head_shape, Vector3(0, 0.13, 0), 30.0, 3.0, true)

	var torso_shape := BoxShape3D.new()
	torso_shape.size = Vector3(0.46, 0.66, 0.32)
	_add_part("torso", Vector3.ZERO, torso_shape, Vector3(0, 1.22, 0), 100.0, 1.0, false)

	for side in [-1, 1]:
		var s := "l" if side < 0 else "r"
		var arm_shape := CapsuleShape3D.new()
		arm_shape.radius = 0.075
		arm_shape.height = 0.7
		_add_part("arm_" + s, Vector3(0.27 * side, 1.47, 0), arm_shape, Vector3(0, -0.32, 0), 35.0, 0.5, true)
		var leg_shape := CapsuleShape3D.new()
		leg_shape.radius = 0.1
		leg_shape.height = 0.92
		_add_part("leg_" + s, Vector3(0.11 * side, 0.9, 0), leg_shape, Vector3(0, -0.45, 0), 45.0, 0.5, true)

	_muzzle = Marker3D.new()
	_muzzle.position = Vector3(0, -1.22, -0.06)
	parts["arm_r"].visual.add_child(_muzzle)


# ---------------------------------------------------------------------- lógica

func _physics_process(delta: float) -> void:
	if not alive:
		return
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	var player := Game.player
	if player == null or Game.game_over:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		_animate(delta, 0.0)
		return

	var to := player.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	var dir := to / maxf(dist, 0.001)
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(delta * 8.0, 1.0))

	var mult := _speed_multiplier()
	var move := Vector3.ZERO
	_stagger = maxf(_stagger - delta, 0.0)
	_attack_cd -= delta

	if _stagger > 0.0:
		pass
	elif kind == Kind.MELEE:
		if dist > 1.2:
			move = dir * speed * mult
		elif _attack_cd <= 0.0 and _swing < 0.0 and not _arm_lost():
			_swing = 0.0
	else:
		if _aim >= 0.0:
			_aim += delta
			_update_laser()
			if _aim >= 0.8:
				_fire_at_player()
				_aim = -1.0
				_attack_cd = randf_range(1.8, 3.2)
				_hide_laser()
		elif dist > 10.0:
			move = dir * speed * mult
		elif dist < 5.0:
			move = -dir * speed * 0.6 * mult
		elif _attack_cd <= 0.0 and not _arm_lost():
			_aim = 0.0
			_ensure_laser()

	if _swing >= 0.0:
		_swing += delta
		if _swing >= 0.35 and _swing - delta < 0.35:
			if dist < 1.7:
				player.take_damage(12.0)
				Sfx.play("stab", player.head_position() + Vector3.DOWN * 0.4)
		if _swing >= 0.7:
			_swing = -1.0
			_attack_cd = 1.0

	velocity.x = move.x
	velocity.z = move.z
	move_and_slide()
	_animate(delta, move.length())


func _speed_multiplier() -> float:
	var legs_lost := int(parts["leg_l"].severed) + int(parts["leg_r"].severed)
	match legs_lost:
		1: return 0.5
		2: return 0.25
	return 1.0


func _arm_lost() -> bool:
	return parts["arm_r"].severed


## Rotación en X positiva lleva el brazo hacia delante (-Z).
func _animate(delta: float, moving: float) -> void:
	_t += delta * (2.0 + moving * 2.2)
	var sw := sin(_t * 2.5) * (0.6 if moving > 0.1 else 0.04)
	var legs_lost := int(parts["leg_l"].severed) + int(parts["leg_r"].severed)
	if legs_lost == 2:
		_visual.position.y = lerpf(_visual.position.y, -0.62, 0.2)
		_visual.rotation.x = lerpf(_visual.rotation.x, -0.9, 0.15)
	else:
		if not parts["leg_l"].severed:
			parts["leg_l"].pivot.rotation.x = sw
		if not parts["leg_r"].severed:
			parts["leg_r"].pivot.rotation.x = -sw
		if legs_lost == 1:
			_visual.rotation.z = lerpf(_visual.rotation.z, 0.2, 0.1)
	if not parts["arm_l"].severed:
		var arm_l: Node3D = parts["arm_l"].pivot
		if kind == Kind.GUNNER:
			arm_l.rotation.x = lerpf(arm_l.rotation.x, 1.3, 0.2)  # sujeta el arma
			arm_l.rotation.z = lerpf(arm_l.rotation.z, -0.5, 0.2)
		else:
			arm_l.rotation.x = -sw * 0.8
	if not parts["arm_r"].severed:
		var arm: Node3D = parts["arm_r"].pivot
		if kind == Kind.GUNNER:
			var target := 1.5 if _aim >= 0.0 else 0.9
			arm.rotation.x = lerpf(arm.rotation.x, target, 0.2)
		elif _swing >= 0.0:
			var t := clampf(_swing / 0.35, 0.0, 1.0)
			arm.rotation.x = lerpf(2.7, 0.5, t * t)
		else:
			arm.rotation.x = lerpf(arm.rotation.x, 0.6 + sw * 0.3, 0.2)


# ------------------------------------------------------------ disparo enemigo

func _muzzle_pos() -> Vector3:
	return _muzzle.global_position if is_instance_valid(_muzzle) else global_position + Vector3.UP * 1.3


func _ensure_laser() -> void:
	if _laser:
		_laser.visible = true
		return
	_laser = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.006, 0.006, 1.0)
	bm.material = Mats.plain(Color(1, 0.1, 0.1), 0.5, 0.0, 2.0)
	_laser.mesh = bm
	_laser.top_level = true
	_laser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_laser)


func _hide_laser() -> void:
	if _laser:
		_laser.visible = false


func _update_laser() -> void:
	if _laser == null or Game.player == null:
		return
	var from := _muzzle_pos()
	var to: Vector3 = Game.player.head_position() + Vector3.DOWN * 0.3
	var len := from.distance_to(to)
	if len < 0.1:
		return
	var b := Basis.looking_at((to - from).normalized(), Vector3.UP)
	_laser.global_transform = Transform3D(b.scaled(Vector3(1, 1, len)), (from + to) * 0.5)


func _fire_at_player() -> void:
	var player := Game.player
	if player == null:
		return
	var from := _muzzle_pos()
	var to: Vector3 = player.head_position() + Vector3.DOWN * 0.3
	Sfx.play("enemy_shot", from)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var blocked := space.intersect_ray(q)
	_tracer(from, to if not blocked else blocked.position)
	if blocked:
		Gore.impact(blocked.position, blocked.normal)
		return
	if randf() < 0.65:
		player.take_damage(8.0)


func _tracer(from: Vector3, to: Vector3) -> void:
	var len := from.distance_to(to)
	if len < 0.1:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.012, 0.012, 1.0)
	bm.material = Mats.plain(Color(1, 0.85, 0.4), 0.5, 0.0, 3.0)
	mi.mesh = bm
	mi.top_level = true
	add_child(mi)
	var b := Basis.looking_at((to - from).normalized(), Vector3.UP)
	mi.global_transform = Transform3D(b.scaled(Vector3(1, 1, len)), (from + to) * 0.5)
	get_tree().create_timer(0.06).timeout.connect(mi.queue_free)


# ----------------------------------------------------------------------- daño

func take_hit(hitbox: Hitbox, damage: float, point: Vector3, dir: Vector3) -> void:
	var part: Dictionary = parts[hitbox.part_name]
	if part.severed:
		return
	var dmg := damage * hitbox.damage_mult
	Gore.blood_burst(point, dir + Vector3.UP * 0.3, int(clampf(damage * 0.6, 8, 30)), 3.0 + damage * 0.05)
	Gore.wall_splat(point, dir, randf_range(0.3, 0.7))
	Sfx.play("hit", point)

	part.hp -= damage
	if alive:
		hp -= dmg
		_stagger = 0.15
		velocity += dir * 1.5
	else:
		hp -= dmg * 0.5

	if randf() < 0.5:
		Gore.floor_splat(point, randf_range(0.4, 0.9))

	if hp <= -70.0 or damage >= 120.0:
		if not part.severable and hp <= 0.0:
			_explode(dir)
			return

	if part.hp <= 0.0 and part.severable:
		_sever(hitbox.part_name, dir)
		if hitbox.part_name == "head" and alive:
			_die(dir)
			return

	if alive and (hp <= 0.0 or (hitbox.part_name == "torso" and part.hp <= 0.0)):
		_die(dir)


func _sever(pname: String, dir: Vector3) -> void:
	var part: Dictionary = parts[pname]
	if part.severed:
		return
	part.severed = true
	var hb: Hitbox = part.hitbox
	(hb.get_child(0) as CollisionShape3D).set_deferred("disabled", true)
	var mi: MeshInstance3D = part.visual
	var origin := mi.global_position
	if pname == "arm_r":
		_hide_laser()
		_aim = -1.0

	var impulse := dir * 4.0 + Vector3.UP * 3.0 + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
	Gore.gib(mi, impulse)
	Gore.blood_burst(origin, Vector3.UP + dir, 30, 5.0)
	Sfx.play("gore", origin, 0.0)

	# muñón sangrante que sigue soltando sangre un rato
	var stump := MeshInstance3D.new()
	stump.mesh = BodyBuilder.sphere(0.065 if pname != "head" else 0.06, 8)
	stump.material_override = Mats.plain(Color(0.45, 0.02, 0.03), 0.2)
	(part.pivot as Node3D).add_child(stump)
	var drip := CPUParticles3D.new()
	drip.amount = 16
	drip.lifetime = 0.6
	drip.local_coords = false
	drip.mesh = Gore._drop_mesh
	drip.direction = Vector3.UP
	drip.spread = 30.0
	drip.initial_velocity_min = 0.8
	drip.initial_velocity_max = 2.0
	drip.gravity = Vector3(0, -9.8, 0)
	drip.emitting = true
	(part.pivot as Node3D).add_child(drip)
	get_tree().create_timer(3.0).timeout.connect(func() -> void:
		if is_instance_valid(drip):
			drip.emitting = false)


func _die(dir: Vector3) -> void:
	if not alive:
		return
	alive = false
	collision_layer = 0
	Game.kills += 1
	Game.add_score(150 if kind == Kind.GUNNER else 100)
	_hide_laser()
	died.emit(self)
	Sfx.play("death", global_position + Vector3.UP * 1.5)
	var tw := create_tween()
	tw.tween_property(_visual, "rotation:x", PI / 2.0 if randf() < 0.5 else -PI / 2.0, 0.5) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_visual, "position:y", 0.15, 0.5)
	tw.tween_callback(func() -> void:
		Gore.floor_splat(global_position, 1.8)
		Gore.blood_burst(global_position + Vector3.UP * 0.2, Vector3.UP, 20, 2.0))
	tw.tween_interval(9.0)
	tw.tween_property(_visual, "position:y", -0.6, 1.5)
	tw.tween_callback(queue_free)


func _explode(dir: Vector3) -> void:
	if alive:
		alive = false
		Game.kills += 1
		Game.add_score(250)
		died.emit(self)
	collision_layer = 0
	_hide_laser()
	Sfx.play("gore", global_position + Vector3.UP, 6.0, 0.7)
	for pname in parts:
		var part: Dictionary = parts[pname]
		if part.severed:
			continue
		part.severed = true
		var impulse := dir * 3.0 + Vector3.UP * randf_range(2.0, 5.0) + \
				Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
		Gore.gib(part.visual, impulse)
	Gore.blood_burst(global_position + Vector3.UP, Vector3.UP, 60, 7.0)
	Gore.blood_burst(global_position + Vector3.UP * 0.5, dir, 40, 5.0)
	for i in 5:
		Gore.floor_splat(global_position + Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.2, 1.2)),
				randf_range(0.6, 1.4))
	queue_free()
