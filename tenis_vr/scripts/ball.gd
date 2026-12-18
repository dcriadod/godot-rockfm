class_name TennisBall
extends Node3D
## La pelota. Usa BallPhysics (la misma que la IA usa para predecir) y detecta los golpes de la
## raqueta del jugador con un barrido entre la posición anterior y la actual de los dos objetos,
## así no la atraviesa aunque el golpe sea muy rápido.
## Lleva una sombra en el suelo y una estela suave para calcular bien la profundidad en VR.

signal bounced(pos: Vector3)
signal net_touched(cord: bool)
signal wall_hit(pos: Vector3)
signal struck(by: int, speed: float)

enum State { HIDDEN, HELD, FREE }

const SUBSTEPS := 2

var state := State.HIDDEN
var phys := BallPhysics.new()
var holder: Node3D  ## mano que sostiene la bola (saque)
var hold_offset := Vector3.ZERO
var last_hitter := -1
var _hit_cd := {}
var _shadow: MeshInstance3D
var _trail: MeshInstance3D
var _trail_pts: Array[Vector3] = []
var _trail_mesh: ImmediateMesh
var _mesh: MeshInstance3D


func _ready() -> void:
	add_to_group("ball")
	_mesh = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = Court.BALL_R
	s.height = Court.BALL_R * 2.0
	s.radial_segments = 16
	s.rings = 8
	_mesh.mesh = s
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.82, 0.95, 0.15)
	m.roughness = 1.0
	m.emission_enabled = true
	m.emission = Color(0.55, 0.65, 0.05)
	m.emission_energy_multiplier = 0.35  # un poco luminosa: se ve mejor en las gafas
	m.rim_enabled = true
	m.rim = 0.6
	_mesh.material_override = m
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	# costura blanca
	var seam := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = Court.BALL_R * 0.98
	tor.outer_radius = Court.BALL_R * 1.04
	tor.rings = 16
	tor.ring_segments = 4
	seam.mesh = tor
	seam.rotation = Vector3(0.6, 0, 0.4)
	seam.material_override = Mats.plain(Color(0.95, 0.95, 0.9), 0.9)
	_mesh.add_child(seam)
	# sombra: disco oscuro proyectado en el suelo
	_shadow = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.12, 0.12)
	q.orientation = PlaneMesh.FACE_Y
	_shadow.mesh = q
	var sm := StandardMaterial3D.new()
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_texture = _shadow_texture()
	sm.albedo_color = Color(0, 0, 0, 0.55)
	_shadow.material_override = sm
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.top_level = true
	add_child(_shadow)
	# estela
	_trail_mesh = ImmediateMesh.new()
	_trail = MeshInstance3D.new()
	_trail.mesh = _trail_mesh
	_trail.top_level = true
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.vertex_color_use_as_albedo = true
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail.material_override = tm
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail)
	hide_ball()


static func _shadow_texture() -> Texture2D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 16.0
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d * d, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


# ===================================================================== estado

func hide_ball() -> void:
	state = State.HIDDEN
	visible = false
	holder = null
	_trail_pts.clear()


## La bola se queda en la mano (o en la mano del rival) hasta que se lance.
func hold(by: Node3D, offset := Vector3.ZERO) -> void:
	state = State.HELD
	holder = by
	hold_offset = offset
	visible = true
	last_hitter = -1
	phys.v = Vector3.ZERO
	phys.w = Vector3.ZERO
	_trail_pts.clear()


## Suelta la bola con una velocidad (lanzamiento del saque, máquina de bolas...).
func launch(pos: Vector3, vel: Vector3, spin := Vector3.ZERO) -> void:
	state = State.FREE
	holder = null
	visible = true
	phys.p = pos
	phys.v = vel
	phys.w = spin
	phys.rng_seed = randi() % 1000
	global_position = pos
	_hit_cd.clear()


## Golpe aplicado por código (rival, máquina): la bola sale con esta velocidad y giro.
func strike(vel: Vector3, spin: Vector3, by: int) -> void:
	if state == State.HELD:
		phys.p = global_position
	state = State.FREE
	holder = null
	phys.v = vel
	phys.w = spin
	phys.rng_seed = randi() % 1000
	last_hitter = by
	_hit_cd.clear()
	Sfx.play("hit", phys.p, linear_to_db(clampf(vel.length() / 25.0, 0.3, 1.4)))
	struck.emit(by, vel.length())


func is_free() -> bool:
	return state == State.FREE


func physics_state() -> BallPhysics:
	return phys


# =================================================================== simulación

func _physics_process(delta: float) -> void:
	for k in _hit_cd.keys():
		_hit_cd[k] -= delta
		if _hit_cd[k] <= 0.0:
			_hit_cd.erase(k)
	match state:
		State.HELD:
			if is_instance_valid(holder):
				global_position = holder.global_transform * hold_offset
				phys.p = global_position
			_update_shadow()
		State.FREE:
			var prev := phys.p
			var dt := delta / SUBSTEPS
			for i in SUBSTEPS:
				var ev := phys.step(dt)
				if ev & BallPhysics.NET_CORD:
					Sfx.play("net", phys.p, -4.0, 1.3)
					net_touched.emit(true)
				if ev & BallPhysics.NET:
					Sfx.play("net", phys.p)
					net_touched.emit(false)
				if ev & BallPhysics.BOUNCE:
					Sfx.play("bounce", phys.p, linear_to_db(clampf(absf(phys.v.y) / 6.0, 0.15, 1.0)))
					bounced.emit(phys.p)
				if ev & BallPhysics.WALL:
					Sfx.play("bounce", phys.p, -6.0, 0.7)
					wall_hit.emit(phys.p)
			_check_rackets(prev, phys.p, delta)
			global_position = phys.p
			_update_shadow()
			_update_trail()


## Barrido contra cada raqueta: se pasa la bola al espacio de la raqueta en el fotograma anterior y
## en el actual; si cruza el plano de las cuerdas dentro del óvalo, hay golpe.
func _check_rackets(prev: Vector3, cur: Vector3, delta: float) -> void:
	for node in get_tree().get_nodes_in_group("rackets"):
		var r := node as Racket
		if r == null or not r.is_active() or _hit_cd.has(r):
			continue
		var a := r.prev_xf.affine_inverse() * prev
		var b := r.global_transform.affine_inverse() * cur
		var hit := r.face_crossing(a, b)
		if hit.is_empty():
			continue
		var local_point: Vector3 = hit.point
		var p_prev := r.prev_xf * local_point
		var p_cur := r.global_transform * local_point
		var racket_v := (p_cur - p_prev) / maxf(delta, 0.0001)
		var n := r.global_transform.basis.x.normalized()
		_apply_racket_hit(r, racket_v, n, p_cur)
		return


func _apply_racket_hit(r: Racket, racket_v: Vector3, n: Vector3, at: Vector3) -> void:
	var rel := phys.v - racket_v
	if rel.dot(n) > 0.0:
		n = -n  # la normal apunta hacia donde sale la bola
	var vn := rel.dot(n)  # negativo: la bola viene hacia las cuerdas
	var vt := rel - n * vn
	# choque bola-raqueta (masa efectiva de la raqueta 0,25 kg, restitución 0,8)
	var mb := 0.057
	var mr := 0.25
	var e := 0.8
	var out_n := (mb * vn - mr * e * vn) / (mb + mr)  # velocidad relativa normal tras el choque
	var out_rel := n * out_n + vt * 0.55  # las cuerdas frenan el deslizamiento
	var v_out := out_rel + racket_v
	# el roce de las cuerdas pone la bola a girar (liftado si se cepilla hacia arriba)
	var spin := n.cross(vt) * (0.9 / Court.BALL_R)
	spin = spin.limit_length(260.0)
	if v_out.length() > 55.0:
		v_out = v_out.normalized() * 55.0
	if Tennis.aim_assist and r.owner_id == Court.PLAYER:
		v_out = _assist(v_out, spin)
	phys.p = at + n * (Court.BALL_R + 0.01)
	phys.v = v_out
	phys.w = spin
	phys.rng_seed = randi() % 1000
	last_hitter = r.owner_id
	_hit_cd[r] = 0.2
	r.on_hit(v_out.length())
	Sfx.play("hit", phys.p, linear_to_db(clampf(v_out.length() / 25.0, 0.3, 1.4)))
	struck.emit(r.owner_id, v_out.length())


## Ayuda al apuntar: si la bola va hacia el campo rival, corrige el ángulo vertical (y un poco el
## lateral) para que caiga dentro respetando la fuerza y la dirección del golpe.
func _assist(v_out: Vector3, spin: Vector3) -> Vector3:
	if v_out.z > -2.0 or v_out.length() < 4.0:
		return v_out  # no va hacia delante: se deja como está
	var flat := Vector3(v_out.x, 0, v_out.z)
	var speed := v_out.length()
	var from := phys.p
	# profundidad deseada según la fuerza: golpes fuertes, más profundos
	var depth := clampf(remap(speed, 8.0, 30.0, 5.5, 10.0), 4.5, 10.5)
	var dir := flat.normalized()
	var along := (-from.z + depth) / maxf(-dir.z, 0.2)
	var target := from + dir * along
	target.x = clampf(target.x, -Court.SINGLES_HALF + 0.45, Court.SINGLES_HALF - 0.45)
	target.z = -depth
	var topspin := spin.dot(Vector3.UP.cross(dir))
	var sol := BallPhysics.solve_shot(from, target, speed, topspin)
	if sol.is_empty():
		return v_out
	var fixed: Vector3 = sol.v
	# mezcla: no se corrige del todo para que la técnica siga contando
	return v_out.lerp(fixed, 0.75)


# ================================================================== efectos

func _update_shadow() -> void:
	var h := maxf(global_position.y, 0.0)
	_shadow.visible = visible
	_shadow.global_position = Vector3(global_position.x, 0.006, global_position.z)
	var s := clampf(1.0 - h * 0.12, 0.35, 1.0)
	_shadow.scale = Vector3(s, 1, s)


func _update_trail() -> void:
	_trail_pts.push_front(global_position)
	if _trail_pts.size() > 7:
		_trail_pts.pop_back()
	_trail_mesh.clear_surfaces()
	if _trail_pts.size() < 2 or phys.v.length() < 6.0:
		return
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else Vector3.UP * 1.7
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _trail_pts.size():
		var p := _trail_pts[i]
		var k := 1.0 - float(i) / _trail_pts.size()
		var fwd := (_trail_pts[maxi(i - 1, 0)] - _trail_pts[mini(i + 1, _trail_pts.size() - 1)]).normalized()
		var side := fwd.cross(eye - p).normalized() * Court.BALL_R * 0.8 * k
		_trail_mesh.surface_set_color(Color(0.9, 1.0, 0.5, 0.35 * k))
		_trail_mesh.surface_add_vertex(p + side)
		_trail_mesh.surface_set_color(Color(0.9, 1.0, 0.5, 0.35 * k))
		_trail_mesh.surface_add_vertex(p - side)
	_trail_mesh.surface_end()
