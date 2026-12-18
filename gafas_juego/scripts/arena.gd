class_name Arena
extends Node3D
## Coliseo de diseño propio: muro de bloques de piedra, puertas en arco con portones de madera,
## suelo de tierra con piedras, gradas y público. Lo repetido usa MultiMesh para las Pico 4.

signal crowd_cheer

@export var radius := 13.0
@export var wall_height := 4.6
@export var segments := 56

## Ángulos de las puertas (radianes). Diagonales para no entrar por la mesa de armas.
const GATE_ANGLES := [PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75]
const GATE_HALF_WIDTH := 0.14  # en radianes (~3,6 m de hueco)
const DOOR_HEIGHT := 3.4

## Palco del emperador: al frente del jugador, entre dos puertas.
const EMPEROR_ANGLE := PI * 1.5
## Segmentos del muro con pinchos (entre columnas y estandartes).
const SPIKE_WALL_SEGMENTS := [1, 29]
const GIFT_SCENES := ["sword", "mace", "axe", "spear", "shield", "hammer"]
const MAX_GIFTS := 3

## Centros de los muros con pinchos (para saber si un gladiador lanzado se clava).
static var spike_wall_points: Array[Vector3] = []

var _crowd_mat: ShaderMaterial
var _excite := 0.0
var _crowd_audio: AudioStreamPlayer
var _crowd_cd := 0.0
var _gifts: Array[Node3D] = []
var _emperor_arm: Node3D
var _emperor_hand: Node3D
var _verdict: Label3D


func _ready() -> void:
	spike_wall_points.clear()
	_build_floor()
	_build_wall()
	_build_spike_walls()
	_build_stands()
	_build_emperor()
	_build_table()
	_build_traps()
	_build_crowd_audio()
	Game.crowd_event.connect(_on_crowd)


func _process(delta: float) -> void:
	_crowd_cd -= delta
	_excite = move_toward(_excite, 0.0, delta * 0.35)
	if _crowd_mat:
		_crowd_mat.set_shader_parameter("excite", _excite)
	if _crowd_audio:
		_crowd_audio.volume_db = lerpf(-22.0, -9.0, _excite)


## Llamado al matar enemigos: el público salta y grita.
func cheer(amount := 0.6) -> void:
	_excite = clampf(_excite + amount, 0.0, 1.0)
	crowd_cheer.emit()


static func near_spike_wall(p: Vector3) -> bool:
	for c in spike_wall_points:
		if Vector2(p.x - c.x, p.z - c.z).length() < 1.3 and p.y < 2.8:
			return true
	return false


# ================================================================ público

## Reacciones del público a lo que pasa en la arena (señal Game.crowd_event).
func _on_crowd(kind: String, amount: int) -> void:
	var player: Node = Game.player
	match kind:
		"cheer":
			cheer(0.5)
			if _crowd_cd <= 0.0:
				Sfx.play_2d("cheer", -6.0)
				_crowd_cd = 1.0
		"big":
			cheer(1.0)
			if _crowd_cd <= 0.0:
				Sfx.play_2d("cheer", 0.0)
				_crowd_cd = 1.2
		"combo":
			cheer(1.0)
			Sfx.play_2d("cheer", 2.0, 1.05)
			_crowd_cd = 1.5
			if player:
				player.show_message("¡COMBO x%d!" % amount, 1.5)
			if amount >= 3:
				throw_gift()
		"gasp":
			if _crowd_cd <= 0.0:
				Sfx.play_2d("gasp", 0.0)
				_crowd_cd = 0.8
		"boo":
			_excite = 0.0
			Sfx.play_2d("boo", 0.0)
			if player:
				player.show_message("¡El público se aburre!\n¡A luchar!", 2.0)


## El público lanza un arma desde las gradas hacia el jugador.
func throw_gift() -> Node3D:
	_gifts = _gifts.filter(func(g: Node3D) -> bool: return is_instance_valid(g))
	if _gifts.size() >= MAX_GIFTS:
		var old := _gifts[0] as MeleeWeapon
		if old and old.is_held():
			return null
		_gifts.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var scene: PackedScene = load("res://scenes/weapons/%s.tscn" % GIFT_SCENES.pick_random())
	var w := scene.instantiate() as MeleeWeapon
	w.is_gift = true
	var a := randf() * TAU
	while _is_gate(a) or absf(angle_difference(a, EMPEROR_ANGLE)) < 0.3:
		a = randf() * TAU
	var start := Vector3(cos(a), 0, sin(a)) * (radius + 1.6) + Vector3.UP * (wall_height + 1.6)
	var target := Vector3.ZERO
	if Game.player:
		target = Game.player.global_position
	target += Vector3(randf_range(-1.5, 1.5), 0.3, randf_range(-1.5, 1.5))
	target = target.limit_length(radius - 2.0)
	get_parent().add_child(w)
	w.global_position = start
	w.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
	var t := 1.4
	w.linear_velocity = (target - start) / t + Vector3.UP * (0.5 * 9.8 * t)
	w.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4))
	_gifts.append(w)
	cheer(0.6)
	Sfx.play_2d("cheer", -4.0, 1.1)
	return w


## Pulgar del emperador al acabar la ronda. Devuelve tras la animación.
func emperor_judge(thumb_up: bool, text: String) -> void:
	if _emperor_arm == null:
		return
	_verdict.text = ""
	var tw := create_tween()
	_emperor_hand.rotation.y = PI / 2  # mano de lado: suspense
	tw.tween_property(_emperor_arm, "rotation:x", 1.4, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.9)
	tw.tween_property(_emperor_hand, "rotation:y", 0.0 if thumb_up else PI, 0.35)
	tw.tween_callback(func() -> void:
		_verdict.text = text
		_verdict.modulate = Color(1, 0.85, 0.3) if thumb_up else Color(1, 0.35, 0.3)
		if thumb_up:
			cheer(1.0)
			Sfx.play_2d("cheer", 2.0)
		else:
			_excite = 0.0
			Sfx.play_2d("boo", 0.0))
	tw.tween_interval(2.5)
	tw.tween_property(_emperor_arm, "rotation:x", 0.0, 0.8)
	tw.tween_callback(func() -> void: _verdict.text = "")
	await tw.finished


static func gate_positions(r: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for a in GATE_ANGLES:
		out.append(Vector3(cos(a), 0, sin(a)) * r)
	return out


func _is_gate(angle: float) -> bool:
	for g in GATE_ANGLES:
		if absf(angle_difference(angle, g)) < GATE_HALF_WIDTH:
			return true
	return false


# ====================================================================== suelo

func _build_floor() -> void:
	var body := _body(Vector3(0, -0.1, 0))
	var size := Vector3(radius * 2 + 30, 0.2, radius * 2 + 30)
	_mesh(body, BodyBuilder.box(size), Vector3.ZERO, Basis(), Mats.dirt(), false)
	_shape(body, size, Vector3.ZERO, Basis())
	# piedras sueltas por la arena
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var pebbles: Array[Transform3D] = []
	for i in 160:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * (radius - 0.8)
		var p := Vector3(cos(a) * r, 0.0, sin(a) * r)
		if p.distance_to(Vector3(0, 0, -1.1)) < 1.4:
			continue  # no bajo la mesa
		var s := rng.randf_range(0.05, 0.16)
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(s * rng.randf_range(1.0, 1.6), s * 0.45, s))
		pebbles.append(Transform3D(b, p + Vector3.UP * s * 0.12))
	var peb := SphereMesh.new()
	peb.radius = 1.0
	peb.height = 2.0
	peb.radial_segments = 7
	peb.rings = 4
	_multimesh(peb, pebbles, Mats.textured("wallstone", Color(0.75, 0.7, 0.65), 1.5, 1.0))


# ====================================================================== muro

func _build_wall() -> void:
	var seg_len := TAU * radius / segments * 1.04
	var wall_xf: Array[Transform3D] = []
	var cap_xf: Array[Transform3D] = []
	var pillar_xf: Array[Transform3D] = []
	var banner_xf: Array[Transform3D] = []
	var banner_col: Array[Color] = []
	var body := _body(Vector3.ZERO)
	for i in segments:
		var a := TAU * (i + 0.5) / segments
		if _is_gate(a):
			continue
		var dir := Vector3(cos(a), 0, sin(a))
		var pos := dir * (radius + 0.5)
		var b := Basis(Vector3.UP, -a + PI / 2)
		wall_xf.append(Transform3D(b, pos + Vector3.UP * wall_height / 2))
		cap_xf.append(Transform3D(b, pos + Vector3.UP * (wall_height + 0.15) - dir * 0.05))
		_shape(body, Vector3(seg_len, wall_height, 1.0), pos + Vector3.UP * wall_height / 2, b)
		if i % 4 == 0:
			pillar_xf.append(Transform3D(b, dir * (radius - 0.05) + Vector3.UP * wall_height / 2))
		elif i % 4 == 2:
			var in_pos := dir * (radius - 0.02) + Vector3.UP * (wall_height - 1.3)
			banner_xf.append(Transform3D(Basis(Vector3.UP, -a - PI / 2), in_pos))
			banner_col.append(Color(0.6, 0.12, 0.08) if (i / 4) % 2 == 0 else Color(0.8, 0.6, 0.18))
	var stone := Mats.stone()
	_multimesh(BodyBuilder.box(Vector3(seg_len, wall_height, 1.0)), wall_xf, stone, [], true)
	var sandstone := Mats.sandstone()
	_multimesh(BodyBuilder.box(Vector3(seg_len + 0.05, 0.3, 1.25)), cap_xf, sandstone, [], true)
	# columnas adosadas: fuste, basa y capitel
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.24
	shaft.bottom_radius = 0.28
	shaft.height = wall_height - 0.6
	shaft.radial_segments = 12
	shaft.rings = 1
	_multimesh(shaft, pillar_xf, sandstone, [], true)
	var base_xf: Array[Transform3D] = []
	var capital_xf: Array[Transform3D] = []
	for xf in pillar_xf:
		base_xf.append(xf.translated(Vector3.UP * (-wall_height / 2 + 0.15)))
		capital_xf.append(xf.translated(Vector3.UP * (wall_height / 2 - 0.15)))
	_multimesh(BodyBuilder.box(Vector3(0.72, 0.3, 0.72)), base_xf, sandstone, [], true)
	_multimesh(BodyBuilder.box(Vector3(0.7, 0.3, 0.7)), capital_xf, sandstone, [], true)
	var banner := QuadMesh.new()
	banner.size = Vector2(0.9, 1.8)
	var banner_mat := Mats.textured("fabricgray", Color.WHITE, 3.0, 1.0, 0.0, false).duplicate() as StandardMaterial3D
	banner_mat.vertex_color_use_as_albedo = true
	banner_mat.vertex_color_is_srgb = true
	banner_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_multimesh(banner, banner_xf, banner_mat, banner_col)

	for g in GATE_ANGLES:
		_build_gate(g)


## Puerta: jambas y arco de dovelas de piedra, túnel y portones de madera abiertos.
func _build_gate(a: float) -> void:
	var out := Vector3(cos(a), 0, sin(a))
	var side := Vector3(-out.z, 0, out.x)
	var face := Basis(Vector3.UP, -a + PI / 2)  # X a lo largo del muro, Z hacia fuera
	var width := 2.0 * GATE_HALF_WIDTH * radius
	var half := width / 2.0
	var center := out * (radius + 0.5)
	var body := _body(Vector3.ZERO)
	var stone := Mats.stone()
	var arch_mat := Mats.sandstone()
	var spring := DOOR_HEIGHT - half  # altura donde arranca el arco

	var arch_top := DOOR_HEIGHT + 0.2
	# muro por encima del arco
	var upper := wall_height - arch_top
	var up_pos: Vector3 = center + Vector3.UP * (arch_top + upper / 2)
	_mesh(body, BodyBuilder.box(Vector3(width + 2.4, upper, 1.0)), up_pos, face, stone)
	_shape(body, Vector3(width + 2.4, upper, 1.0), up_pos, face)
	for s: int in [-1, 1]:
		# jamba hasta lo alto del arco (tapa la unión con el muro)
		var jp: Vector3 = center + side * s * (half + 0.6) + Vector3.UP * (arch_top / 2)
		_mesh(body, BodyBuilder.box(Vector3(1.2, arch_top, 1.2)), jp, face, stone)
		_shape(body, Vector3(1.2, arch_top, 1.2), jp, face)
		# imposta donde arranca el arco
		var ip: Vector3 = center + side * s * (half + 0.3) + Vector3.UP * spring
		_mesh(body, BodyBuilder.box(Vector3(0.7, 0.22, 1.4)), ip, face, arch_mat)
		# enjuta: relleno entre la curva del arco y el muro de encima
		var sh := arch_top - (spring + 0.75 * half)
		var sp: Vector3 = center + side * s * (0.775 * half) + Vector3.UP * (arch_top - sh / 2)
		_mesh(body, BodyBuilder.box(Vector3(0.45 * half, sh, 1.0)), sp, face, stone)
	# dovelas del arco
	var blocks := 9
	for i in blocks:
		var t := (i + 0.5) / blocks * PI
		var local := Vector3(cos(t) * (half + 0.2), sin(t) * (half + 0.2), 0)
		var p: Vector3 = center + side * local.x * -1.0 + Vector3.UP * (spring + local.y)
		var rot := face * Basis(Vector3(0, 0, 1), -(t - PI / 2))
		var key := 1.25 if i == blocks / 2 else 1.0
		_mesh(body, BodyBuilder.box(Vector3(0.42 * key, 0.5 * key, 1.35)), p, rot, arch_mat)

	# túnel oscuro
	var dark := Mats.plain(Color(0.05, 0.04, 0.035), 1.0)
	var back := out * (radius + 3.2) + Vector3.UP * 2.0
	_mesh(body, BodyBuilder.box(Vector3(width + 0.6, 4.0, 0.2)), back, face, dark, false)
	_shape(body, Vector3(width + 0.6, 4.0, 0.4), back, face)
	for s: int in [-1, 1]:
		var tunnel: Vector3 = out * (radius + 1.9) + side * s * (half + 0.15) + Vector3.UP * 2.0
		_mesh(body, BodyBuilder.box(Vector3(0.3, 4.0, 2.8)), tunnel, face, dark, false)
		_shape(body, Vector3(0.3, 4.0, 2.8), tunnel, face)
		_door(out * (radius + 1.0) + side * s * (half - 0.05), face, s, half, a)
	# antorchas a los lados del arco
	for s: int in [-1, 1]:
		var tp: Vector3 = out * (radius - 0.1) + side * s * (half + 1.0) + Vector3.UP * 2.4
		_mesh(self, BodyBuilder.cylinder(0.05, 0.35, 6), tp, Basis(), Mats.wood())
		_mesh(self, BodyBuilder.sphere(0.1, 8), tp + Vector3.UP * 0.23, Basis(), Mats.plain(Color(1, 0.55, 0.15), 0.5, 0.0, 4.0), false)


## Hoja de portón de madera abierta hacia el túnel, con bandas de hierro y argolla.
func _door(hinge: Vector3, face: Basis, s: int, half: float, _a: float) -> void:
	var w := half - 0.05
	var root := Node3D.new()
	root.position = hinge
	root.basis = face * Basis(Vector3.UP, s * deg_to_rad(-55))
	add_child(root)
	var wood := Mats.door_wood()
	var iron := Mats.metal(Color(0.18, 0.18, 0.19))
	var dx := -s * w / 2.0
	_mesh(root, BodyBuilder.box(Vector3(w, DOOR_HEIGHT - 0.1, 0.12)), Vector3(dx, (DOOR_HEIGHT - 0.1) / 2, 0), Basis(), wood)
	for y in [0.6, 1.8, 2.9]:
		_mesh(root, BodyBuilder.box(Vector3(w, 0.1, 0.16)), Vector3(dx, y, 0), Basis(), iron)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.06
	ring.outer_radius = 0.09
	_mesh(root, ring, Vector3(dx * 1.6, 1.3, -0.1), Basis(Vector3(1, 0, 0), PI / 2), iron)


# ==================================================================== gradas

func _build_stands() -> void:
	var tier_xf: Array[Transform3D] = []
	var people_xf: Array[Transform3D] = []
	var colors: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for t in 6:
		var r := radius + 1.5 + t * 1.1
		var y := wall_height + 0.3 + t * 0.75
		var count := int(TAU * r / 1.6)
		var seg := TAU * r / count * 1.03
		for i in count:
			var a := TAU * (i + 0.5) / count
			var b := Basis(Vector3.UP, -a + PI / 2)
			var p := Vector3(cos(a), 0, sin(a)) * r
			# sobre las puertas la grada empieza por encima del túnel para que se vea su interior oscuro
			var bottom := DOOR_HEIGHT + 0.6 if _is_gate(a) else 0.0
			tier_xf.append(Transform3D(b * Basis.from_scale(Vector3(seg, y - bottom, 1.15)), p + Vector3.UP * ((y + bottom) / 2.0)))
			for k in 3:
				if rng.randf() < 0.2:
					continue
				if t < 3 and absf(angle_difference(a, EMPEROR_ANGLE)) < 0.13:
					continue  # hueco para el palco del emperador
				var aa := a + (k - 1) * (seg / r) * 0.32 + rng.randf_range(-0.03, 0.03)
				var dir := Vector3(cos(aa), 0, sin(aa))
				var h := rng.randf_range(0.92, 1.04)  # altura variable
				var pp := dir * (r - 0.15) + Vector3.UP * (y + 1.05 * h)
				# el impostor mira al centro de la arena (+Z del quad hacia dentro)
				people_xf.append(Transform3D(Basis.looking_at(dir).scaled(Vector3.ONE * h), pp))
				# r: variante del atlas, g: umbral para levantar los brazos, b: brillo, a: fase
				colors.append(Color((rng.randi() % 8 + 0.5) / 8.0, rng.randf_range(0.05, 0.95),
					rng.randf_range(0.75, 1.0), rng.randf()))
	_multimesh(BodyBuilder.box(Vector3.ONE), tier_xf, Mats.sandstone())

	_crowd_mat = ShaderMaterial.new()
	_crowd_mat.shader = _crowd_shader()
	_crowd_mat.set_shader_parameter("atlas", load("res://assets/textures/crowd_atlas.png"))
	var quad := QuadMesh.new()
	quad.size = Vector2(1.05, 2.1)
	_multimesh(quad, people_xf, _crowd_mat, colors)


## Público con impostores (fotos del modelo humano renderizadas con tools/bake_crowd.gd).
## Se anima en la GPU: cada espectador oscila con su fase y, al animarse, salta y levanta los brazos.
func _crowd_shader() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode cull_disabled, unshaded;
uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform float excite = 0.0;
varying vec2 cell;
varying float shade;
void vertex() {
	float phase = COLOR.a * 6.2831;
	float idle = sin(TIME * 2.0 + phase) * 0.02;
	float jump = abs(sin(TIME * 7.0 + phase)) * 0.22 * excite;
	VERTEX.y += idle + jump;
	float up = step(COLOR.g, excite) + step(0.985, sin(TIME * 0.4 + phase * 9.0));
	cell = vec2(floor(COLOR.r * 8.0), min(up, 1.0));
	shade = COLOR.b;
}
void fragment() {
	vec4 t = texture(atlas, (UV + cell) / vec2(8.0, 2.0));
	if (t.a < 0.5) {
		discard;
	}
	ALBEDO = t.rgb * shade * 0.95;
}
"""
	return s


# ============================================================ mesa de armas

func _build_table() -> void:
	_table(Vector3(0, 0, -1.1), Vector2(2.0, 0.8))
	_table(Vector3(1.8, 0, -0.3), Vector2(0.9, 1.4))  # escudo y martillo


func _table(pos: Vector3, size: Vector2) -> void:
	var body := _body(pos)
	var wood := Mats.wood()
	_mesh(body, BodyBuilder.box(Vector3(size.x, 0.07, size.y)), Vector3(0, 0.86, 0), Basis(), wood)
	for x in [-size.x / 2 + 0.08, size.x / 2 - 0.08]:
		for z in [-size.y / 2 + 0.07, size.y / 2 - 0.07]:
			_mesh(body, BodyBuilder.box(Vector3(0.08, 0.83, 0.08)), Vector3(x, 0.415, z), Basis(), wood)
	_shape(body, Vector3(size.x, 0.9, size.y), Vector3(0, 0.45, 0), Basis())


# ================================================================== trampas

func _build_traps() -> void:
	for a in [0.0, PI * 0.5, PI, PI * 1.5]:
		var trap := SpikeTrap.new()
		trap.position = Vector3(cos(a), 0, sin(a)) * 5.5
		trap.rotation.y = -a
		add_child(trap)


## Paneles de madera con pinchos de hierro en el muro: lanzar a un gladiador contra ellos lo ensarta.
func _build_spike_walls() -> void:
	var wood := Mats.door_wood()
	var iron := Mats.metal(Color(0.4, 0.4, 0.42))
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.04
	cone.height = 0.4
	cone.radial_segments = 6
	cone.rings = 1
	var spikes: Array[Transform3D] = []
	for i: int in SPIKE_WALL_SEGMENTS:
		var a := TAU * (i + 0.5) / segments
		var dir := Vector3(cos(a), 0, sin(a))
		var face := Basis(Vector3.UP, -a + PI / 2)  # X a lo largo del muro, Z hacia fuera
		var c := dir * (radius - 0.04) + Vector3.UP * 1.35
		spike_wall_points.append(c)
		_mesh(self, BodyBuilder.box(Vector3(1.4, 1.9, 0.08)), c, face, wood)
		for bx in [-0.6, 0.6]:
			_mesh(self, BodyBuilder.box(Vector3(0.08, 1.95, 0.1)), c + face.x * bx, face, iron)
		for x in 5:
			for y in 5:
				var p := c + face.x * (-0.56 + x * 0.28) + Vector3.UP * (-0.72 + y * 0.36) - dir * 0.24
				# el cono apunta hacia el centro de la arena
				spikes.append(Transform3D(Basis(dir.cross(Vector3.UP).normalized(), PI / 2) * Basis.IDENTITY, p))
	_multimesh(cone, spikes, iron)


# ================================================================ emperador

## Palco con toldo púrpura sobre el muro y el emperador, que da su veredicto con el pulgar.
func _build_emperor() -> void:
	var dir := Vector3(cos(EMPEROR_ANGLE), 0, sin(EMPEROR_ANGLE))
	var face := Basis(Vector3.UP, -EMPEROR_ANGLE + PI / 2)
	var base := dir * (radius + 0.75) + Vector3.UP * wall_height
	var purple := Mats.plain(Color(0.36, 0.07, 0.34), 0.9)
	var gold := Mats.metal(Color(0.85, 0.65, 0.25))
	var marble := Mats.sandstone()
	# suelo del palco, colgadura en el muro y toldo sobre columnas
	_mesh(self, BodyBuilder.box(Vector3(3.6, 0.35, 1.7)), base + Vector3.UP * 0.18, face, marble)
	_mesh(self, BodyBuilder.box(Vector3(3.2, 1.6, 0.05)), dir * (radius - 0.06) + Vector3.UP * (wall_height - 0.95), face, purple)
	_mesh(self, BodyBuilder.box(Vector3(3.3, 0.08, 0.07)), dir * (radius - 0.08) + Vector3.UP * (wall_height - 0.15), face, gold)
	for sx in [-1.6, 1.6]:
		for sz in [-0.7, 0.7]:
			_mesh(self, BodyBuilder.cylinder(0.07, 2.3, 10), base + face.x * sx + dir * sz + Vector3.UP * 1.5, Basis(), marble)
	_mesh(self, BodyBuilder.box(Vector3(3.6, 0.14, 1.8)), base + Vector3.UP * 2.7, face, purple)
	_mesh(self, BodyBuilder.box(Vector3(3.7, 0.06, 1.9)), base + Vector3.UP * 2.62, face, gold)

	# emperador: toga blanca, banda púrpura, cabeza del modelo base con corona de laurel
	var emp := Node3D.new()
	add_child(emp)
	emp.global_position = base + Vector3.UP * 0.35 - dir * 0.1
	emp.basis = Basis.looking_at(-dir).scaled(Vector3.ONE * 1.3)  # mira al centro de la arena
	var skin := Mats.plain(Color(0.78, 0.6, 0.48), 0.7)
	_mesh(emp, BodyBuilder.cylinder(0.3, 1.25, 16), Vector3(0, 0.62, 0), Basis(), Mats.plain(Color(0.92, 0.9, 0.84), 0.9))
	_mesh(emp, BodyBuilder.box(Vector3(0.16, 1.1, 0.63)), Vector3(0, 0.7, 0), Basis(Vector3(0, 0, 1), 0.5), purple)
	var head := MeshInstance3D.new()
	head.mesh = GladiatorAnatomy.get_mesh(1, "head")
	head.position = Vector3(0, 1.22, 0)
	emp.add_child(head)
	var laurel := TorusMesh.new()
	laurel.inner_radius = 0.09
	laurel.outer_radius = 0.12
	_mesh(emp, laurel, Vector3(0, 1.43, -0.02), Basis.from_scale(Vector3(1.0, 0.5, 1.15)), gold)
	# brazo derecho con la mano bien grande para que se vea desde la arena
	_emperor_arm = Node3D.new()
	_emperor_arm.position = Vector3(0.32, 1.15, 0)
	emp.add_child(_emperor_arm)
	_mesh(_emperor_arm, BodyBuilder.capsule(0.07, 0.6), Vector3(0, -0.28, 0), Basis(), purple)
	_emperor_hand = Node3D.new()
	_emperor_hand.position = Vector3(0, -0.62, 0)
	_emperor_hand.scale = Vector3.ONE * 2.2
	_emperor_arm.add_child(_emperor_hand)
	_mesh(_emperor_hand, BodyBuilder.box(Vector3(0.09, 0.1, 0.09)), Vector3.ZERO, Basis(), skin)
	# pulgar: apunta a -Z local, que es "arriba" con el brazo extendido
	_mesh(_emperor_hand, BodyBuilder.capsule(0.022, 0.11), Vector3(0, 0.0, -0.08), Basis(Vector3(1, 0, 0), PI / 2), skin)
	_verdict = Label3D.new()
	_verdict.font_size = 96
	_verdict.pixel_size = 0.012
	_verdict.outline_size = 18
	_verdict.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_verdict.position = base + Vector3.UP * 3.4 - dir * 0.6
	add_child(_verdict)


# =================================================================== sonido

## Murmullo de multitud generado (ruido filtrado en bucle). Sube al matar enemigos.
func _build_crowd_audio() -> void:
	const RATE := 22050
	var n := RATE * 4
	var data := PackedByteArray()
	data.resize(n * 2)
	var y1 := 0.0
	var y2 := 0.0
	for i in n:
		y1 += (randf_range(-1, 1) - y1) * 0.08
		y2 += (y1 - y2) * 0.3
		var t := float(i) / RATE
		var swell := 0.75 + 0.25 * sin(t * TAU * 0.5) * sin(t * TAU * 0.25 + 1.0)
		data.encode_s16(i * 2, int(clampf(y2 * 3.5 * swell, -1, 1) * 20000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = n
	_crowd_audio = AudioStreamPlayer.new()
	_crowd_audio.stream = w
	_crowd_audio.volume_db = -22.0
	_crowd_audio.autoplay = true
	add_child(_crowd_audio)


# ================================================================ utilidades

func _body(pos: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = pos
	b.collision_layer = 1
	b.collision_mask = 0
	add_child(b)
	return b


func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, basis: Basis, mat: Material, shadow := true) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = Transform3D(basis, pos)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _shape(parent: Node3D, size: Vector3, pos: Vector3, basis: Basis) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(basis, pos)
	parent.add_child(cs)


func _multimesh(mesh: Mesh, xforms: Array[Transform3D], mat: Material, colors: Array[Color] = [],
		shadow := false) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
