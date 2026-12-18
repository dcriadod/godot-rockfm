class_name Projectile
extends Node3D
## Flecha del arquero y red del reciario. Vuelan en parábola y comprueban el choque con un rayo
## entre la posición anterior y la nueva (no atraviesan nada aunque vayan rápido).
## Las armas y el escudo del jugador las paran (capa de bloqueo).

enum Type { ARROW, NET }

const GUARD_LAYER := 256
const HURT_LAYER := 512
const GRAVITY := 9.8

var type: Type = Type.ARROW
var velocity := Vector3.ZERO
var _life := 6.0
var _stuck := false


## Lanza un proyectil desde from hacia target con la velocidad dada (corrige la caída).
static func launch(p_type: Type, from: Vector3, target: Vector3, speed: float) -> Projectile:
	var root := Engine.get_main_loop().current_scene as Node
	if root == null:
		return null
	var p := Projectile.new()
	p.type = p_type
	var d := target - from
	var t := maxf(d.length() / speed, 0.05)
	p.velocity = d / t + Vector3.UP * (0.5 * GRAVITY * t)
	root.add_child(p)
	p.global_position = from
	p._build()
	return p


func _build() -> void:
	var mi := MeshInstance3D.new()
	if type == Type.ARROW:
		var groups := [
			[Mats.plain(Color(0.45, 0.3, 0.15), 0.8), [[BodyBuilder.cylinder(0.006, 0.7, 5), BodyBuilder.at(Vector3(0, 0, 0.35), Vector3(PI / 2, 0, 0)), Color.WHITE]]],
		]
		mi.mesh = BodyBuilder.merge(groups[0][1])
		mi.material_override = groups[0][0]
		var tip := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.014
		cone.height = 0.06
		cone.radial_segments = 4
		tip.mesh = cone
		tip.rotation.x = -PI / 2
		tip.position.z = -0.02
		tip.material_override = Mats.plain(Color(0.4, 0.4, 0.42), 0.4, 0.8)
		add_child(tip)
		var fl := MeshInstance3D.new()
		fl.mesh = BodyBuilder.box(Vector3(0.002, 0.04, 0.1))
		fl.position.z = 0.64
		fl.material_override = Mats.plain(Color(0.85, 0.85, 0.8), 0.9)
		add_child(fl)
	else:
		# red: cuadrícula de cuerdas que gira en el aire
		var pieces := []
		for i in 7:
			var o := -0.45 + i * 0.15
			pieces.append([BodyBuilder.box(Vector3(0.9, 0.012, 0.012)), BodyBuilder.at(Vector3(0, 0, o)), Color.WHITE])
			pieces.append([BodyBuilder.box(Vector3(0.012, 0.012, 0.9)), BodyBuilder.at(Vector3(o, 0, 0)), Color.WHITE])
		mi.mesh = BodyBuilder.merge(pieces)
		mi.material_override = Mats.plain(Color(0.75, 0.68, 0.5), 0.95)
		_life = 3.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Mesh"
	add_child(mi)


func _physics_process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	if _stuck:
		return
	velocity.y -= GRAVITY * delta
	var from := global_position
	var to := from + velocity * delta
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | GUARD_LAYER | HURT_LAYER)
	q.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		global_position = to
		if type == Type.ARROW:
			if velocity.length() > 0.1:
				look_at(to + velocity, Vector3.UP)
		else:
			rotate_y(delta * 6.0)
		return
	_on_hit(hit.collider, hit.position)


func _on_hit(collider: Object, point: Vector3) -> void:
	global_position = point
	var area := collider as Area3D
	if area and area.collision_layer & GUARD_LAYER:
		var w := area.get_parent() as MeleeWeapon
		if w:
			w.on_parry(point)
		else:
			Sfx.play("clang", point)
		_drop()
		return
	if area and area.collision_layer & HURT_LAYER:
		var player := Game.player
		if player:
			if type == Type.ARROW:
				player.take_damage(10.0)
				Sfx.play("stab", point)
			elif player.has_method("entangle"):
				player.entangle(3.0)
		queue_free()
		return
	# suelo o muro: la flecha se queda clavada un rato; la red cae
	if type == Type.ARROW:
		_stuck = true
		Sfx.play("thud", point, -10.0, 1.6)
		_life = 6.0
	else:
		_drop()


func _drop() -> void:
	# bloqueada: cae al suelo y desaparece
	_stuck = true
	_life = 1.5
	var tw := create_tween()
	tw.tween_property(self, "global_position", global_position + Vector3(0, -global_position.y, 0), 0.5)
