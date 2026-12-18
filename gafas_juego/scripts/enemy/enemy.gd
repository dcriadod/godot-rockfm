class_name Enemy
extends CharacterBody3D
## Gladiador enemigo (diseño propio). Vivo: cuerpo animado con miembros "blandos" (muelles).
## Muerto: ragdoll de cuerpos rígidos unidos por articulaciones que se puede seguir despedazando.

signal died(enemy: Enemy)

enum Kind { RECRUIT, BRUTE }

const GRAVITY := 20.0
const HITBOX_LAYER := 128
const RAGDOLL_LAYER := 16
const GUARD_LAYER := 256
const HURT_LAYER := 512
const MAX_CORPSES := 5
const WOB_STIFF := 110.0
const WOB_DAMP := 9.0

static var _mesh_cache := {}
static var _material: StandardMaterial3D
static var _corpses: Array[Enemy] = []

@export var kind: Kind = Kind.RECRUIT
@export var max_hp := 100.0
@export var speed := 1.8

var hp := 100.0
var alive := true
## nombre -> {pivot, visual, hitbox, hp, severed, severable, base, wob, wob_v, body, joint}
var parts := {}

var _visual: Node3D
var _size := 1.0
var _t := randf() * 10.0
var _state := "chase"
var _state_t := 0.0
var _attack_cd := 1.5
var _swing_done := false
var _weapon_area: Area3D
var _knock := Vector3.ZERO
var _torso_wob := Vector3.ZERO
var _torso_wob_v := Vector3.ZERO
var _rag_bodies: Array[RigidBody3D] = []
var _joints: Array[Joint3D] = []
var _grabber: Node3D  # puño del jugador que lo tiene agarrado
var _grab_offset := Vector3.ZERO


func _ready() -> void:
	if kind == Kind.BRUTE:
		_size = 1.15
		max_hp *= 1.8
		speed *= 0.75
	hp = max_hp
	collision_layer = 2
	collision_mask = 1
	add_to_group("enemies")
	var cs := CollisionShape3D.new()
	cs.name = "Capsule"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3 * _size
	cap.height = 1.8 * _size
	cs.shape = cap
	cs.position.y = 0.9 * _size
	add_child(cs)
	_build_body()


# ================================================================ construcción

static func _get_material() -> StandardMaterial3D:
	if _material == null:
		# Colores lisos por vértice: estilo caricaturesco y una sola llamada de dibujo por parte.
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.6
		_material.rim_enabled = true
		_material.rim = 0.08
		_material.rim_tint = 0.7
	return _material


func _palette() -> Dictionary:
	return GladiatorAnatomy.palette(kind)


## Malla horneada de cada parte (tools/bake_gladiators.gd), compartida entre enemigos del mismo tipo.
func _get_mesh(pname: String) -> ArrayMesh:
	var key := "%d:%s" % [kind, pname]
	if not _mesh_cache.has(key):
		_mesh_cache[key] = GladiatorAnatomy.get_mesh(kind, pname)
	return _mesh_cache[key]


func _add_part(pname: String, pivot_pos: Vector3, shape: Shape3D, shape_pos: Vector3,
		part_hp: float, mult: float, severable: bool) -> void:
	var mesh := _get_mesh(pname)
	var pivot := Node3D.new()
	pivot.name = pname
	# las mallas horneadas del modelo base traen su propio pivote (hombro, cadera, cuello)
	pivot.position = mesh.get_meta("pivot", pivot_pos)
	_visual.add_child(pivot)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if mesh.surface_get_material(0) == null:
		mi.material_override = _get_material()  # malla de respaldo con color por vértice
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	pivot.add_child(mi)
	# La zona golpeable cuelga de la malla para seguirla si se separa del cuerpo.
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
	mi.add_child(hb)
	parts[pname] = {
		"pivot": pivot, "visual": mi, "hitbox": hb, "hp": part_hp * (1.6 if kind == Kind.BRUTE else 1.0),
		"severed": false, "severable": severable, "base": Vector3.ZERO,
		"wob": Vector3.ZERO, "wob_v": Vector3.ZERO, "body": null, "joint": null,
		"splay": float(mesh.get_meta("splay", 0.0)),
	}


func _build_body() -> void:
	_visual = Node3D.new()
	_visual.name = "Visual"
	_visual.scale = Vector3.ONE * _size
	add_child(_visual)

	var head_shape := SphereShape3D.new()
	head_shape.radius = 0.15
	_add_part("head", Vector3(0, 1.56, 0), head_shape, Vector3(0, 0.15, 0), 30.0, 2.5, true)

	var torso_shape := BoxShape3D.new()
	torso_shape.size = Vector3(0.6, 0.68, 0.38)
	_add_part("torso", Vector3.ZERO, torso_shape, Vector3(0, 1.22, 0), 120.0, 1.0, false)

	for side in [-1, 1]:
		var s := "l" if side < 0 else "r"
		var arm_shape := CapsuleShape3D.new()
		arm_shape.radius = 0.1
		arm_shape.height = 0.74
		_add_part("arm_" + s, Vector3(0.35 * side, 1.48, 0), arm_shape, Vector3(0, -0.32, 0), 30.0, 0.5, true)
		var leg_shape := CapsuleShape3D.new()
		leg_shape.radius = 0.12
		leg_shape.height = 0.92
		_add_part("leg_" + s, Vector3(0.11 * side, 0.9, 0), leg_shape, Vector3(0, -0.45, 0), 40.0, 0.5, true)

	# zona del arma enemiga: detecta el arma del jugador (bloqueo) y su cuerpo (daño)
	_weapon_area = Area3D.new()
	_weapon_area.collision_layer = 0
	_weapon_area.collision_mask = GUARD_LAYER | HURT_LAYER
	_weapon_area.monitorable = false
	var grip: Vector3 = (parts["arm_r"].visual as MeshInstance3D).mesh.get_meta("grip", Vector3(0, -0.66, 0))
	_weapon_area.position = grip + Vector3(0, -0.29, 0)
	var ws := CollisionShape3D.new()
	var wb := BoxShape3D.new()
	wb.size = Vector3(0.16, 0.5, 0.16) if kind == Kind.BRUTE else Vector3(0.08, 0.5, 0.1)
	ws.shape = wb
	_weapon_area.add_child(ws)
	parts["arm_r"].visual.add_child(_weapon_area)


# ======================================================================= IA

func _physics_process(delta: float) -> void:
	if not alive:
		return
	if _state == "grabbed":
		_grabbed_process(delta)
		return
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	var player := Game.player
	var move := Vector3.ZERO
	_state_t += delta
	_attack_cd -= delta
	_knock = _knock.move_toward(Vector3.ZERO, delta * 8.0)

	if player and not Game.game_over:
		var to := player.global_position - global_position
		to.y = 0.0
		var dist := to.length()
		var dir := to / maxf(dist, 0.001)
		var reach := 1.3 * _size
		var turn := 8.0 if _state == "chase" or _state == "windup" else 1.5
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(delta * turn, 1.0))
		match _state:
			"chase":
				if dist > reach:
					move = dir * speed * _speed_multiplier()
				elif _attack_cd <= 0.0 and not parts["arm_r"].severed:
					_set_state("windup")
			"windup":
				if _state_t >= (0.8 if kind == Kind.BRUTE else 0.55):
					_set_state("swing")
					_swing_done = false
			"swing":
				if not _swing_done:
					_check_weapon_contact()
				if _state_t >= 0.28:
					_set_state("recover")
			"recover":
				if _state_t >= 0.45:
					_attack_cd = randf_range(0.6, 1.6)
					_set_state("chase")
			"stagger":
				if _state_t >= 0.9:
					_attack_cd = randf_range(0.5, 1.2)
					_set_state("chase")

	velocity.x = move.x + _knock.x
	velocity.z = move.z + _knock.z
	move_and_slide()
	_animate(delta, move.length())


func _set_state(s: String) -> void:
	_state = s
	_state_t = 0.0


func _check_weapon_contact() -> void:
	var hurt: Area3D = null
	for a in _weapon_area.get_overlapping_areas():
		if a.collision_layer & GUARD_LAYER:
			var w := a.get_parent() as MeleeWeapon
			if w and w.is_held():
				_parried(w, _weapon_area.global_position)
				return
		elif a.collision_layer & HURT_LAYER:
			hurt = a
	if hurt:
		_swing_done = true
		Game.player.take_damage(22.0 if kind == Kind.BRUTE else 12.0)
		Sfx.play("thud" if kind == Kind.BRUTE else "stab", _weapon_area.global_position)


func _parried(w: MeleeWeapon, point: Vector3) -> void:
	_swing_done = true
	w.on_parry(point)
	_set_state("stagger")
	_add_wob("arm_r", Vector3(-6, 0, 0))
	_torso_wob_v += Vector3(-2.5, 0, 0)
	_knock = global_basis.z * 1.5


func _speed_multiplier() -> float:
	var legs_lost := int(parts["leg_l"].severed) + int(parts["leg_r"].severed)
	match legs_lost:
		1: return 0.45
		2: return 0.25
	return 1.0


# ================================================================== agarre

func is_grabbed() -> bool:
	return _state == "grabbed" and is_instance_valid(_grabber)


func is_grabbed_by(who: Node3D) -> bool:
	return alive and _state == "grabbed" and _grabber == who


## El jugador lo agarra: deja de atacar y sigue a la mano.
func grab_by(who: Node3D) -> bool:
	if not alive or is_grabbed():
		return false
	_grabber = who
	_grab_offset = global_position - who.global_position
	_swing_done = true
	_set_state("grabbed")
	_torso_wob_v += Vector3(-2.0, 0, 0)
	return true


## Al soltarlo sale despedido con la velocidad de la mano y se queda aturdido.
func release_grab(who: Node3D, throw_vel: Vector3) -> void:
	if _grabber != who or _state != "grabbed":
		return
	_grabber = null
	var v := throw_vel / _size
	_knock = Vector3(v.x, 0, v.z) * 1.4
	velocity.y = clampf(v.y, -2.0, 6.0)
	_set_state("stagger")


func _grabbed_process(delta: float) -> void:
	_state_t += delta
	# el bruto se suelta antes; si el puño desaparece, también
	if not is_instance_valid(_grabber) or _state_t > (2.0 if kind == Kind.BRUTE else 3.5):
		release_grab(_grabber, Vector3.ZERO)
		return
	var target := _grabber.global_position + _grab_offset
	target.y = maxf(target.y, 0.0)
	var follow := 12.0 / (_size * _size)  # el bruto pesa más y va más retrasado
	velocity = ((target - global_position) * follow).limit_length(8.0)
	move_and_slide()
	# forcejeo: patalea y manotea
	if randf() < delta * 6.0:
		_add_wob(["arm_l", "arm_r", "leg_l", "leg_r", "head"].pick_random(),
		Vector3(randf_range(-5, 5), 0, randf_range(-5, 5)))
	_animate(delta, 0.0)


# ================================================================== animación

func _animate(delta: float, moving: float) -> void:
	_t += delta * (2.0 + moving * 2.5)
	var sw := sin(_t * 2.4) * (0.55 if moving > 0.1 else 0.05)
	var legs_lost := int(parts["leg_l"].severed) + int(parts["leg_r"].severed)
	parts["leg_l"].base = Vector3(sw, 0, 0)
	parts["leg_r"].base = Vector3(-sw, 0, 0)
	parts["arm_l"].base = Vector3(-sw * 0.7 + 0.2, 0, parts["arm_l"].splay - 0.06)
	parts["head"].base = Vector3.ZERO
	var arm := 0.5 + sw * 0.3
	match _state:
		"windup":
			arm = lerpf(0.5, 2.9, clampf(_state_t / 0.35, 0.0, 1.0))
		"swing":
			var t := clampf(_state_t / 0.22, 0.0, 1.0)
			arm = lerpf(2.9, 0.1, t * t)
		"recover":
			arm = lerpf(0.1, 0.5, clampf(_state_t / 0.45, 0.0, 1.0))
		"stagger":
			arm = 1.8
	parts["arm_r"].base = Vector3(arm, 0, parts["arm_r"].splay + 0.04)

	var base_rot := Vector3.ZERO
	var base_y := 0.0
	if legs_lost == 2:
		base_y = -0.62 * _size
		base_rot = Vector3(-0.9, 0, 0)
	elif legs_lost == 1:
		base_rot = Vector3(0, 0, 0.2)
	if _state == "windup":
		base_rot.x += 0.15
	elif _state == "swing":
		base_rot.x -= 0.2

	# muelles: los golpes desplazan cada parte y vuelven a su sitio rebotando
	for pname in parts:
		var p: Dictionary = parts[pname]
		if p.severed or pname == "torso":
			continue
		p.wob_v += (-WOB_STIFF * p.wob - WOB_DAMP * p.wob_v) * delta
		p.wob += p.wob_v * delta
		(p.pivot as Node3D).rotation = p.base + p.wob
	_torso_wob_v += (-WOB_STIFF * 0.7 * _torso_wob - WOB_DAMP * _torso_wob_v) * delta
	_torso_wob += _torso_wob_v * delta
	_visual.rotation = _visual.rotation.lerp(base_rot, 0.15) + _torso_wob * delta * 10.0
	_visual.position.y = lerpf(_visual.position.y, base_y, 0.2)


func _add_wob(pname: String, impulse: Vector3) -> void:
	if parts.has(pname) and not parts[pname].severed:
		parts[pname].wob_v += impulse


## Eje de giro local para un golpe en dirección dir (mundo).
func _hit_axis(dir: Vector3) -> Vector3:
	var local := global_basis.inverse() * dir
	local.y = 0.0
	return Vector3.UP.cross(local.normalized()) * -1.0 if local.length() > 0.01 else Vector3.RIGHT


# ======================================================================= daño

func take_hit(hitbox: Hitbox, damage: float, point: Vector3, dir: Vector3,
		force := 1.0, can_sever := true, blunt := false) -> void:
	var pname := hitbox.part_name
	var part: Dictionary = parts[pname]
	if part.severed:
		return
	var dmg := damage * hitbox.damage_mult
	Gore.blood_burst(point, dir + Vector3.UP * 0.4, int(clampf(damage * 0.5, 8, 35)), 2.5 + damage * 0.05)
	if damage > 25.0:
		Gore.wall_splat(point, dir, randf_range(0.3, 0.8))
	if randf() < 0.6:
		Gore.floor_splat(point, randf_range(0.4, 1.0))
	Sfx.play("hit", point)
	if damage > 50.0:
		Sfx.play("gore", point, -4.0)

	part.hp -= damage
	hp -= dmg if alive else dmg * 0.3

	if not alive:
		var body: RigidBody3D = part.body
		if is_instance_valid(body):
			body.apply_impulse(dir * force * 2.0, point - body.global_position)
	else:
		var axis := _hit_axis(dir)
		_add_wob(pname, axis * force * 2.5)
		_torso_wob_v += axis * force * (0.8 if pname == "torso" else 0.3)
		_knock += Vector3(dir.x, 0, dir.z) * force * (0.5 if blunt else 0.25)
		if force > 4.0 and _state != "swing" and _state != "grabbed":
			_set_state("stagger")

	if blunt and pname == "head" and damage >= 55.0:
		_crush_head(dir)
		return
	if can_sever and part.severable and part.hp <= 0.0:
		_sever(pname, dir, force)
		if alive and pname == "head":
			Game.add_score(50)
			_die(dir)
			return
	if alive and hp <= 0.0:
		_die(dir)


func _sever(pname: String, dir: Vector3, force := 4.0) -> void:
	var part: Dictionary = parts[pname]
	if part.severed:
		return
	part.severed = true
	var mi: MeshInstance3D = part.visual
	var origin: Vector3 = (part.pivot as Node3D).global_position
	var impulse := dir * clampf(force, 2.0, 6.0) + Vector3.UP * 2.5
	if pname == "arm_r":
		_weapon_area.monitoring = false
		if _state in ["windup", "swing"]:
			_set_state("stagger")
	if alive:
		Game.add_score(25)
		Gore.gib(mi, impulse)
	else:
		# en el ragdoll el miembro ya es un cuerpo rígido: basta con romper la articulación
		var joint: Joint3D = part.joint
		if is_instance_valid(joint):
			joint.queue_free()
		var body: RigidBody3D = part.body
		if is_instance_valid(body):
			body.apply_central_impulse(impulse * body.mass)
	Gore.blood_burst(origin, Vector3.UP + dir * 0.5, 40, 5.0)
	Sfx.play("gore", origin)
	_bleeding_stump(part.pivot if alive else _torso_node(), origin)


func _torso_node() -> Node3D:
	var b = parts["torso"].body
	return b if is_instance_valid(b) else parts["torso"].pivot


## Chorro de sangre que sale del muñón durante unos segundos.
func _bleeding_stump(parent: Node3D, at: Vector3) -> void:
	var stump := MeshInstance3D.new()
	stump.mesh = BodyBuilder.sphere(0.065, 8)
	stump.material_override = Mats.plain(Color(0.5, 0.02, 0.03), 0.25)
	parent.add_child(stump)
	stump.global_position = at
	var jet := CPUParticles3D.new()
	jet.amount = 24
	jet.lifetime = 0.7
	jet.local_coords = false
	jet.mesh = Gore._drop_mesh
	jet.direction = Vector3.UP
	jet.spread = 25.0
	jet.initial_velocity_min = 1.5
	jet.initial_velocity_max = 3.0
	jet.gravity = Vector3(0, -9.8, 0)
	jet.emitting = true
	stump.add_child(jet)
	get_tree().create_timer(4.0).timeout.connect(func() -> void:
		if is_instance_valid(jet):
			jet.emitting = false)


func _crush_head(dir: Vector3) -> void:
	var part: Dictionary = parts["head"]
	part.severed = true
	var mi: MeshInstance3D = part.visual
	var at := mi.global_position + Vector3.UP * 0.15 * _size
	mi.visible = false
	(part.hitbox.get_child(0) as CollisionShape3D).set_deferred("disabled", true)
	Gore.blood_burst(at, Vector3.UP + dir, 60, 6.0)
	Gore.blood_burst(at, dir, 30, 4.0)
	for i in 6:
		var chunk := MeshInstance3D.new()
		chunk.mesh = BodyBuilder.sphere(randf_range(0.03, 0.06), 6)
		chunk.material_override = Mats.plain(_palette().skin if i % 2 else Color(0.5, 0.03, 0.04), 0.5)
		get_tree().current_scene.add_child(chunk)
		chunk.global_position = at + Vector3(randf_range(-0.1, 0.1), randf_range(-0.05, 0.1), randf_range(-0.1, 0.1))
		Gore.gib(chunk, dir * 3.0 + Vector3(randf_range(-2, 2), randf_range(1, 4), randf_range(-2, 2)))
	Sfx.play("gore", at, 4.0, 0.8)
	Game.add_score(75)
	if alive:
		_die(dir)
	else:
		_bleeding_stump(_torso_node(), at)


# ========================================================== muerte y ragdoll

func _die(dir: Vector3) -> void:
	if not alive:
		return
	alive = false
	collision_layer = 0
	($Capsule as CollisionShape3D).set_deferred("disabled", true)
	_weapon_area.monitoring = false
	Game.kills += 1
	Game.add_score(200 if kind == Kind.BRUTE else 100)
	died.emit(self)
	Sfx.play("death", global_position + Vector3.UP * 1.5)
	_make_ragdoll(dir)
	_register_corpse()


func _make_ragdoll(dir: Vector3) -> void:
	var root := get_tree().current_scene
	var inherited := velocity + dir * 2.0 + _knock
	var torso := _make_body(parts["torso"], 9.0, root, inherited)
	for pname in ["head", "arm_l", "arm_r", "leg_l", "leg_r"]:
		var part: Dictionary = parts[pname]
		if part.severed:
			continue
		var body := _make_body(part, 2.5 if pname.begins_with("leg") else 1.8, root, inherited)
		var joint := ConeTwistJoint3D.new()
		root.add_child(joint)
		joint.global_position = (part.pivot as Node3D).global_position
		joint.global_basis = (part.pivot as Node3D).global_basis.orthonormalized()
		joint.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, deg_to_rad(80 if pname == "head" else 120))
		joint.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, deg_to_rad(40))
		joint.node_a = joint.get_path_to(torso)
		joint.node_b = joint.get_path_to(body)
		part.joint = joint
		_joints.append(joint)


func _make_body(part: Dictionary, mass: float, root: Node, vel: Vector3) -> RigidBody3D:
	var mi: MeshInstance3D = part.visual
	# cogible con el grip (XR Tools): al agarrar una parte, el resto del cuerpo cuelga de ella
	var rb := XRToolsPickable.new()
	rb.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	rb.release_mode = XRToolsPickable.ReleaseMode.UNFROZEN
	rb.ranged_grab_method = XRToolsPickable.RangedMethod.NONE
	rb.collision_layer = RAGDOLL_LAYER
	rb.collision_mask = 1 | 4
	rb.mass = mass
	rb.linear_damp = 0.3
	rb.angular_damp = 1.5
	root.add_child(rb)
	rb.global_transform = mi.global_transform.orthonormalized()
	var aabb := mi.mesh.get_aabb()
	mi.reparent(rb, true)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = (aabb.size * _size).max(Vector3.ONE * 0.1)
	cs.shape = box
	cs.position = aabb.get_center() * _size
	rb.add_child(cs)
	rb.linear_velocity = vel
	part.body = rb
	_rag_bodies.append(rb)
	return rb


## Mantiene un número limitado de cadáveres para no castigar el rendimiento.
func _register_corpse() -> void:
	_corpses.append(self)
	while _corpses.size() > MAX_CORPSES:
		var old: Enemy = _corpses.pop_front()
		if is_instance_valid(old):
			old.remove_corpse()
	get_tree().create_timer(40.0).timeout.connect(func() -> void:
		if is_instance_valid(self):
			_corpses.erase(self)
			remove_corpse())


func remove_corpse() -> void:
	for j in _joints:
		if is_instance_valid(j):
			j.queue_free()
	for b in _rag_bodies:
		if is_instance_valid(b):
			b.queue_free()
	queue_free()
