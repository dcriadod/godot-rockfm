extends Node3D
## Recinto militar en el desierto. Se genera por código con materiales compartidos.
## Los objetos repetidos (sacos, bidones, cajas) usan MultiMesh: una llamada de dibujo por tipo.

@export var half_size := 18.0
@export var wall_height := 3.5

var _sandbags: Array[Transform3D] = []
var _barrels: Array[Transform3D] = []
var _crates: Array[Transform3D] = []


func _ready() -> void:
	_build_ground()
	_build_walls()
	_build_cover()
	_flush_multimeshes()
	_build_table()


# ------------------------------------------------------------------- terreno

func _build_ground() -> void:
	_static_box(Vector3(0, -0.1, 0), Vector3(half_size * 2 + 40, 0.2, half_size * 2 + 40), Mats.sand())


func _build_walls() -> void:
	var t := 0.6
	var h := wall_height
	var s := half_size
	# muro perimetral: hormigón abajo, revoco arriba
	for side in [[Vector3(0, 0, -s), Vector3(s * 2, 0, t)], [Vector3(0, 0, s), Vector3(s * 2, 0, t)],
			[Vector3(-s, 0, 0), Vector3(t, 0, s * 2)], [Vector3(s, 0, 0), Vector3(t, 0, s * 2)]]:
		var pos: Vector3 = side[0]
		var size: Vector3 = side[1]
		_static_box(pos + Vector3(0, 0.6, 0), Vector3(size.x, 1.2, size.z), Mats.concrete())
		_static_box(pos + Vector3(0, 1.2 + (h - 1.2) / 2, 0), Vector3(size.x, h - 1.2, size.z) * Vector3(1, 1, 1),
				Mats.plaster())
		# remate superior
		_box_visual(pos + Vector3(0, h + 0.06, 0), Vector3(size.x + 0.1, 0.12, size.z + 0.1), Mats.concrete())
	# torres de esquina
	for x in [-s, s]:
		for z in [-s, s]:
			_static_box(Vector3(x, 2.5, z), Vector3(1.6, 5.0, 1.6), Mats.bricks())
			_box_visual(Vector3(x, 5.1, z), Vector3(2.0, 0.2, 2.0), Mats.concrete())
	# edificios de fondo, fuera del recinto, como referencia de horizonte
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in 14:
		var ang := TAU * i / 14.0 + rng.randf_range(-0.1, 0.1)
		var dist := rng.randf_range(26.0, 34.0)
		var size := Vector3(rng.randf_range(4, 8), rng.randf_range(3, 7), rng.randf_range(4, 8))
		var p := Vector3(cos(ang) * dist, size.y / 2.0, sin(ang) * dist)
		_box_visual(p, size, Mats.plaster() if i % 3 else Mats.bricks())


# ---------------------------------------------------------------- coberturas

func _build_cover() -> void:
	# líneas de sacos terreros (en arco o rectas)
	_sandbag_wall(Vector3(-6, 0, -6), 3.0, 0.0, 3)
	_sandbag_wall(Vector3(6, 0, -7), 3.0, PI / 2, 3)
	_sandbag_wall(Vector3(-8, 0, 5), 3.5, 0.2, 2)
	_sandbag_wall(Vector3(0, 0, 9), 4.0, 0.0, 3)
	_sandbag_wall(Vector3(3, 0, 3.5), 2.0, -0.4, 2)
	_sandbag_wall(Vector3(-3.5, 0, 2.5), 2.0, 0.5, 2)

	# barreras de hormigón tipo "jersey"
	for b in [[Vector3(-12, 0, -1), 0.0], [Vector3(12, 0, 0), PI / 2], [Vector3(10, 0, 10), 0.6],
			[Vector3(-11, 0, -11), -0.7], [Vector3(0, 0, -12), 0.0]]:
		_jersey(b[0], b[1])

	# contenedores marítimos
	_container(Vector3(-13.5, 0, 7), PI / 2, Color(0.45, 0.18, 0.12))
	_container(Vector3(13, 0, -9), 0.1, Color(0.18, 0.3, 0.38))
	_container(Vector3(9, 0, 13.5), 0.0, Color(0.35, 0.37, 0.22))

	# cajas de madera y bidones
	for c in [Vector3(8, 0, 6), Vector3(8.8, 0, 6.2), Vector3(8.4, 0.8, 6.1), Vector3(-9, 0, -8),
			Vector3(-9.8, 0, -7.6), Vector3(4, 0, -10), Vector3(-2, 0, 12.5), Vector3(-1.2, 0, 12.6)]:
		_crate(c, randf() * 0.4)
	for b in [Vector3(7, 0, -3), Vector3(7.5, 0, -2.4), Vector3(-7, 0, 9.5), Vector3(-6.4, 0, 10),
			Vector3(12, 0, 5), Vector3(-12.5, 0, 2.5), Vector3(2, 0, -13.5)]:
		_barrel(b)


func _sandbag_wall(center: Vector3, length: float, yaw: float, rows: int) -> void:
	var count := int(length / 0.5)
	var basis := Basis(Vector3.UP, yaw)
	for r in rows:
		var offset := 0.25 if r % 2 else 0.0
		for i in count:
			var x := -length / 2.0 + 0.25 + i * 0.5 + offset
			if x > length / 2.0:
				continue
			var local := Vector3(x, 0.11 + r * 0.2, 0)
			var rot := Basis(Vector3.UP, yaw + randf_range(-0.08, 0.08))
			_sandbags.append(Transform3D(rot, center + basis * local))
	# colisión única para toda la fila
	_collider(center + Vector3(0, rows * 0.1, 0), Vector3(length + 0.25, rows * 0.2, 0.4), yaw)


func _jersey(pos: Vector3, yaw: float) -> void:
	var body := _body_at(pos, yaw)
	var mat := Mats.concrete()
	_mesh_child(body, BodyBuilder.box(Vector3(2.4, 0.35, 0.6)), Vector3(0, 0.175, 0), mat)
	_mesh_child(body, BodyBuilder.box(Vector3(2.4, 0.5, 0.28)), Vector3(0, 0.6, 0), mat)
	_shape_child(body, Vector3(2.4, 0.85, 0.55), Vector3(0, 0.425, 0))


func _container(pos: Vector3, yaw: float, color: Color) -> void:
	var body := _body_at(pos, yaw)
	var size := Vector3(6.0, 2.6, 2.44)
	var mat := Mats.metal(color)
	_mesh_child(body, BodyBuilder.box(size), Vector3(0, size.y / 2, 0), mat)
	# nervios verticales en los laterales
	for i in 11:
		var x := -size.x / 2 + 0.25 + i * 0.55
		for zs in [-1, 1]:
			_mesh_child(body, BodyBuilder.box(Vector3(0.08, size.y - 0.1, 0.04)),
					Vector3(x, size.y / 2, zs * (size.z / 2 + 0.02)), mat)
	_shape_child(body, size, Vector3(0, size.y / 2, 0))


func _crate(pos: Vector3, yaw: float) -> void:
	_crates.append(Transform3D(Basis(Vector3.UP, yaw), pos + Vector3(0, 0.4, 0)))
	_collider(pos + Vector3(0, 0.4, 0), Vector3(0.8, 0.8, 0.8), yaw)


func _barrel(pos: Vector3) -> void:
	_barrels.append(Transform3D(Basis(Vector3.UP, randf() * TAU), pos + Vector3(0, 0.45, 0)))
	var body := _body_at(pos, 0.0)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.3
	cyl.height = 0.9
	cs.shape = cyl
	cs.position.y = 0.45
	body.add_child(cs)


func _flush_multimeshes() -> void:
	var bag := CapsuleMesh.new()
	bag.radius = 0.12
	bag.height = 0.5
	bag.radial_segments = 8
	bag.rings = 2
	_multimesh(bag, _sandbags, Mats.fabric(Color(0.72, 0.62, 0.45)),
			Basis(Vector3.FORWARD, PI / 2).scaled(Vector3(1, 1, 1.6)))
	_multimesh(BodyBuilder.box(Vector3(0.8, 0.8, 0.8)), _crates, Mats.textured("wood049", Color(0.8, 0.65, 0.5), 1.2, 0.9, 0.0, false))
	var drum := CylinderMesh.new()
	drum.top_radius = 0.3
	drum.bottom_radius = 0.3
	drum.height = 0.9
	drum.radial_segments = 14
	_multimesh(drum, _barrels, Mats.metal(Color(0.25, 0.32, 0.2)))


func _multimesh(mesh: Mesh, xforms: Array[Transform3D], mat: Material, local := Basis.IDENTITY) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		var xf := xforms[i]
		mm.set_instance_transform(i, Transform3D(xf.basis * local, xf.origin))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


# -------------------------------------------------------------- mesa de armas

func _build_table() -> void:
	var body := _body_at(Vector3(0, 0, -1.6), 0.0)
	var wood := Mats.wood()
	_mesh_child(body, BodyBuilder.box(Vector3(1.6, 0.06, 0.7)), Vector3(0, 0.87, 0), wood)
	for x in [-0.72, 0.72]:
		for z in [-0.28, 0.28]:
			_mesh_child(body, BodyBuilder.box(Vector3(0.07, 0.84, 0.07)), Vector3(x, 0.42, z), wood)
	_shape_child(body, Vector3(1.6, 0.9, 0.7), Vector3(0, 0.45, 0))


# ------------------------------------------------------------------- utilidades

func _body_at(pos: Vector3, yaw: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = yaw
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	return body


func _mesh_child(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _shape_child(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	parent.add_child(cs)


func _collider(pos: Vector3, size: Vector3, yaw: float) -> void:
	_shape_child(_body_at(pos, yaw), size, Vector3.ZERO)


func _static_box(pos: Vector3, size: Vector3, mat: Material) -> void:
	var body := _body_at(pos, 0.0)
	_mesh_child(body, BodyBuilder.box(size), Vector3.ZERO, mat)
	_shape_child(body, size, Vector3.ZERO)


func _box_visual(pos: Vector3, size: Vector3, mat: Material) -> void:
	_mesh_child(self, BodyBuilder.box(size), pos, mat)
