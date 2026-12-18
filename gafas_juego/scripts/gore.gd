extends Node
## Efectos de sangre y despedazamiento (autoload "Gore").

const MAX_SPLATS := 70
const MAX_GIBS := 40
const SPLAT_VARIANTS := 5

var _splats: Array[MeshInstance3D] = []
var _gibs: Array[RigidBody3D] = []
var _blood_mat: StandardMaterial3D
var _drop_mesh: SphereMesh
var _splat_mesh: QuadMesh
var _splat_mats: Array[StandardMaterial3D] = []
var _spark_mesh: SphereMesh


func _ready() -> void:
	_blood_mat = StandardMaterial3D.new()
	_blood_mat.albedo_color = Color(0.42, 0.01, 0.02)
	_blood_mat.roughness = 0.15
	_blood_mat.metallic_specular = 0.8

	_drop_mesh = SphereMesh.new()
	_drop_mesh.radius = 0.018
	_drop_mesh.height = 0.036
	_drop_mesh.radial_segments = 6
	_drop_mesh.rings = 3
	_drop_mesh.material = _blood_mat

	_splat_mesh = QuadMesh.new()
	_splat_mesh.size = Vector2.ONE
	for i in SPLAT_VARIANTS:
		var m := StandardMaterial3D.new()
		m.albedo_texture = ImageTexture.create_from_image(_make_splat_image(i))
		m.albedo_color = Color(0.32, 0.0, 0.01)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.roughness = 0.3
		m.metallic_specular = 0.35
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_splat_mats.append(m)

	_spark_mesh = SphereMesh.new()
	_spark_mesh.radius = 0.01
	_spark_mesh.height = 0.02
	_spark_mesh.radial_segments = 4
	_spark_mesh.rings = 2
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(1, 0.8, 0.3)
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spark_mesh.material = sm


## Mancha irregular: mancha central deformada con ruido, salpicaduras y regueros.
func _make_splat_image(seed_value: int) -> Image:
	const S := 64
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234 + seed_value * 977
	var noise := FastNoiseLite.new()
	noise.seed = seed_value * 31 + 7
	noise.frequency = 0.07
	var img := Image.create(S, S, false, Image.FORMAT_LA8)
	img.fill(Color(1, 1, 1, 0))
	var c := Vector2(S / 2.0, S / 2.0)
	var blobs := [[c, S * 0.26]]
	for i in rng.randi_range(10, 18):
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(0.25, 0.46) * S
		blobs.append([c + Vector2.from_angle(ang) * dist, rng.randf_range(0.8, 2.8)])
	for i in rng.randi_range(3, 6):
		# reguero desde el centro hacia fuera
		var ang := rng.randf() * TAU
		for k in 6:
			var t := k / 6.0
			blobs.append([c + Vector2.from_angle(ang) * (0.2 + t * 0.22) * S, lerpf(3.5, 1.0, t)])
	for y in S:
		for x in S:
			var p := Vector2(x, y)
			var wobble := 1.0 + noise.get_noise_2d(x, y) * 0.5
			for b in blobs:
				if p.distance_to(b[0]) < (b[1] as float) * wobble:
					var l := 1.0 - noise.get_noise_2d(x * 3, y * 3) * 0.3
					img.set_pixel(x, y, Color(l, l, l, 1.0))
					break
	return img


func _root() -> Node:
	return get_tree().current_scene


## Chorro de sangre en pos que sale hacia dir.
func blood_burst(pos: Vector3, dir: Vector3, amount := 14, speed := 3.5) -> void:
	var root := _root()
	if root == null:
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = amount
	p.lifetime = 0.9
	p.mesh = _drop_mesh
	p.direction = dir.normalized() if dir.length() > 0.01 else Vector3.UP
	p.spread = 35.0
	p.initial_velocity_min = speed * 0.35
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.8
	p.emitting = true
	root.add_child(p)
	p.global_position = pos
	get_tree().create_timer(1.3).timeout.connect(p.queue_free)


## Mancha de sangre sobre una superficie.
func splat(pos: Vector3, normal: Vector3, size := 0.5) -> void:
	var root := _root()
	if root == null or normal.is_zero_approx():
		return  # el rayo empezó dentro del objeto: no hay normal
	normal = normal.normalized()
	var mi: MeshInstance3D
	if _splats.size() >= MAX_SPLATS:
		mi = _splats.pop_front()
		if not is_instance_valid(mi):
			return
	else:
		mi = MeshInstance3D.new()
		mi.mesh = _splat_mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	mi.material_override = _splat_mats.pick_random()
	_splats.append(mi)
	var up := Vector3.FORWARD if absf(normal.y) > 0.9 else Vector3.UP
	var b := Basis.looking_at(-normal, up)
	b = b.rotated(normal, randf() * TAU)
	var s := size * randf_range(0.7, 1.3)
	mi.global_transform = Transform3D(b.scaled(Vector3(s, s, s)), pos + normal * (0.005 + _splats.size() * 0.0001))


## Proyecta sangre hacia el suelo bajo pos.
func floor_splat(pos: Vector3, size := 0.8) -> void:
	var world := get_viewport().find_world_3d()
	if world == null:
		return
	var space := world.direct_space_state
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.3, pos + Vector3.DOWN * 3.0, 1)
	var r := space.intersect_ray(q)
	if r:
		splat(r.position, r.normal, size)


## Salpica la pared u objeto que haya detrás de un impacto.
func wall_splat(pos: Vector3, dir: Vector3, size := 0.5) -> void:
	var world := get_viewport().find_world_3d()
	if world == null:
		return
	var q := PhysicsRayQueryParameters3D.create(pos, pos + dir.normalized() * 2.5, 1)
	var r := world.direct_space_state.intersect_ray(q)
	if r:
		splat(r.position, r.normal, size)


## Convierte un trozo del cuerpo en un objeto físico que sale despedido.
func gib(part_visual: MeshInstance3D, impulse: Vector3) -> XRToolsPickable:
	var root := _root()
	if root == null or part_visual == null or part_visual.mesh == null:
		return null
	var aabb := part_visual.mesh.get_aabb()
	if _gibs.size() >= MAX_GIBS:
		var old: RigidBody3D = _gibs.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var scale := part_visual.global_basis.get_scale()
	# los trozos se pueden coger con el grip y lanzar
	var rb := XRToolsPickable.new()
	rb.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	rb.release_mode = XRToolsPickable.ReleaseMode.UNFROZEN
	rb.ranged_grab_method = XRToolsPickable.RangedMethod.NONE
	rb.collision_layer = 16
	rb.collision_mask = 1 | 4
	rb.mass = 2.0
	root.add_child(rb)
	# Los cuerpos físicos no admiten escala: la escala se queda en la malla.
	rb.global_transform = part_visual.global_transform.orthonormalized()
	if part_visual.is_inside_tree():
		part_visual.reparent(rb, true)
	else:
		rb.add_child(part_visual)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = (aabb.size * scale).max(Vector3.ONE * 0.08)
	cs.shape = box
	cs.position = aabb.get_center() * scale
	rb.add_child(cs)
	# rastro de sangre
	var trail := CPUParticles3D.new()
	trail.amount = 12
	trail.lifetime = 0.5
	trail.local_coords = false
	trail.mesh = _drop_mesh
	trail.direction = Vector3.DOWN
	trail.spread = 25.0
	trail.initial_velocity_min = 0.2
	trail.initial_velocity_max = 0.9
	trail.gravity = Vector3(0, -9.8, 0)
	trail.emitting = true
	rb.add_child(trail)
	rb.apply_central_impulse(impulse * rb.mass)
	rb.apply_torque_impulse(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 2.0)
	rb.body_entered.connect(func(_b: Node) -> void:
		if rb.linear_velocity.length() > 2.0:
			floor_splat(rb.global_position, 0.4))
	rb.contact_monitor = true
	rb.max_contacts_reported = 1
	_gibs.append(rb)
	get_tree().create_timer(1.5).timeout.connect(func() -> void:
		if is_instance_valid(trail):
			trail.emitting = false)
	get_tree().create_timer(16.0).timeout.connect(func() -> void:
		if is_instance_valid(rb) and not rb.is_picked_up():
			rb.queue_free())
	return rb


## Chispas al impactar contra el entorno.
func impact(pos: Vector3, normal: Vector3) -> void:
	var root := _root()
	if root == null:
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 6
	p.lifetime = 0.25
	p.mesh = _spark_mesh
	p.direction = normal
	p.spread = 50.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.0
	p.emitting = true
	root.add_child(p)
	p.global_position = pos
	get_tree().create_timer(0.6).timeout.connect(p.queue_free)
	if randf() < 0.3:
		Sfx.play("ricochet", pos)
